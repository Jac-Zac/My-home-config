import Foundation
import SQLite3

struct ThreadRow: Codable {
  let id: String
  let title: String
  let project: String
  let provider: String
  let state: String
  let time: String
  let unreviewed: Bool
}

struct Snapshot: Codable {
  let environment: String
  let rows: [ThreadRow]
}

// Use T3's read-only projections. The active runs and pending requests have
// partial indexes, and the finished section only looks back one day.
let query = """
  WITH signals AS (
    SELECT thread_id, provider,
           CASE WHEN max(status IN ('preparing', 'starting', 'running')) THEN 'running'
                WHEN max(status = 'waiting') THEN 'waiting'
                ELSE 'queued' END AS state,
           max(requested_at) AS time
    FROM orchestration_v2_projection_runs
    WHERE status IN ('queued', 'preparing', 'starting', 'running', 'waiting')
      AND provider IN ('codex', 'claudeAgent')
    GROUP BY thread_id, provider
    UNION ALL
    SELECT req.thread_id, t.default_provider, 'attention', max(req.created_at)
    FROM orchestration_v2_projection_runtime_requests req
    JOIN orchestration_v2_projection_threads t USING (thread_id)
    WHERE req.status = 'pending'
    GROUP BY req.thread_id
    UNION ALL
    SELECT t.thread_id, r.provider, 'finished', max(r.completed_at)
    FROM orchestration_v2_projection_threads t
    JOIN orchestration_v2_projection_runs r USING (thread_id)
    WHERE t.deleted_at IS NULL AND t.archived_at IS NULL
      AND t.updated_at >= strftime('%Y-%m-%dT%H:%M:%fZ', 'now', '-1 day')
      AND r.completed_at >= strftime('%Y-%m-%dT%H:%M:%fZ', 'now', '-1 day')
      AND r.status = 'completed'
      AND r.provider IN ('codex', 'claudeAgent')
    GROUP BY t.thread_id, r.provider
  )
  SELECT t.thread_id, t.title, coalesce(p.title, ''), s.provider, s.state, s.time,
         CASE WHEN s.state = 'finished'
                   AND coalesce(julianday(json_extract(t.payload_json, '$.lastVisitedAt')) < julianday(s.time), 1)
              THEN (
                SELECT latest.status = 'completed' AND latest.completed_at = s.time
                FROM orchestration_v2_projection_runs latest
                WHERE latest.thread_id = s.thread_id
                ORDER BY latest.ordinal DESC
                LIMIT 1
              )
              ELSE 0 END AS unreviewed
  FROM signals s
  JOIN orchestration_v2_projection_threads t USING (thread_id)
  LEFT JOIN projection_projects p ON p.project_id = t.project_id
  WHERE t.deleted_at IS NULL AND t.archived_at IS NULL
    AND s.provider IN ('codex', 'claudeAgent')
    AND json_extract(t.payload_json, '$.lineage.relationshipToParent') IS NOT 'subagent'
  ORDER BY s.time DESC, t.thread_id, s.provider, s.state
  """

func readSnapshot(_ directory: String) -> Snapshot? {
  var db: OpaquePointer?
  let opened = sqlite3_open_v2(directory + "/statev2.sqlite", &db, SQLITE_OPEN_READONLY, nil)
  defer { sqlite3_close(db) }
  guard opened == SQLITE_OK else { return nil }
  sqlite3_busy_timeout(db, 120)

  var statement: OpaquePointer?
  guard sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK else { return nil }
  defer { sqlite3_finalize(statement) }

  func column(_ index: Int32) -> String {
    sqlite3_column_text(statement, index).map { String(cString: $0) } ?? ""
  }
  var rows: [ThreadRow] = []
  var code = sqlite3_step(statement)
  while code == SQLITE_ROW {
    rows.append(ThreadRow(
      id: column(0), title: String(column(1).prefix(120)), project: String(column(2).prefix(60)),
      provider: column(3), state: column(4), time: column(5),
      unreviewed: sqlite3_column_int(statement, 6) != 0
    ))
    code = sqlite3_step(statement)
  }
  guard code == SQLITE_DONE else { return nil }
  let environment = try? String(contentsOfFile: directory + "/environment-id", encoding: .utf8)
  return Snapshot(environment: environment?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "", rows: rows)
}

let args = CommandLine.arguments
guard args.count == 2 || args.count == 4 else { exit(2) }
let directory = args[1]
let encoder = JSONEncoder()
encoder.outputFormatting = .sortedKeys

if args.count == 2 {
  guard let snapshot = readSnapshot(directory), let json = try? encoder.encode(snapshot) else { exit(1) }
  FileHandle.standardOutput.write(json)
  exit(0)
}

guard let barParent = pid_t(args[2]), barParent > 1, kill(barParent, 0) == 0 else { exit(1) }
// SbarLua arms a 60-second alarm before exec. This watcher exits with its Lua parent.
alarm(0)
let barCommand = args[3]
let parent = DispatchSource.makeProcessSource(identifier: barParent, eventMask: .exit, queue: .main)
parent.setEventHandler { exit(0) }
parent.resume()

var files: [String: DispatchSourceFileSystemObject] = [:]
var server: DispatchSourceProcess?
var serverPID: pid_t?
var scheduled = false
var previous: Data?

func serverIsRunning() -> Bool {
  let data = FileManager.default.contents(atPath: directory + "/server-runtime.json")
  let state = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
  let pid = state?["pid"] as? pid_t
  let live = pid.flatMap { $0 > 1 && kill($0, 0) == 0 ? $0 : nil }
  if live != serverPID {
    server?.cancel()
    server = live.map {
      let source = DispatchSource.makeProcessSource(identifier: $0, eventMask: .exit, queue: .main)
      source.setEventHandler { scheduleRead() }
      source.resume()
      return source
    }
    serverPID = live
  }
  return live != nil
}

func readAndPublish() {
  let snapshot = serverIsRunning() ? readSnapshot(directory) : Snapshot(environment: "", rows: [])
  guard let snapshot, let data = try? encoder.encode(snapshot), data != previous else { return }
  let command = Process()
  command.executableURL = URL(fileURLWithPath: barCommand)
  command.arguments = ["--trigger", "t3_activity_changed", "SNAPSHOT=" + String(decoding: data, as: UTF8.self)]
  if (try? command.run()) != nil { previous = data }
}

func scheduleRead() {
  guard !scheduled else { return }
  scheduled = true
  // Coalesce streaming writes. In an idle T3 environment this timer never runs.
  DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
    scheduled = false
    readAndPublish()
  }
}

func watch(_ path: String, changes: @escaping () -> Void) {
  guard files[path] == nil else { return }
  let fd = open(path, O_EVTONLY)
  guard fd >= 0 else { return }
  let source = DispatchSource.makeFileSystemObjectSource(
    fileDescriptor: fd, eventMask: [.write, .extend, .rename, .delete, .revoke], queue: .main
  )
  source.setEventHandler {
    if let events = files[path]?.data, !events.intersection([.rename, .delete, .revoke]).isEmpty {
      files.removeValue(forKey: path)?.cancel()
    }
    changes()
  }
  source.setCancelHandler { close(fd) }
  files[path] = source
  source.resume()
}

func watchDatabase() {
  watch(directory + "/statev2.sqlite") { watchDatabase(); scheduleRead() }
  watch(directory + "/statev2.sqlite-wal") { watchDatabase(); scheduleRead() }
}

watch(directory) { watchDatabase(); scheduleRead() }
guard files[directory] != nil else { exit(1) }
watchDatabase()
readAndPublish()
dispatchMain()
