# Personal JupyterLab settings. Unspecified options use Jupyter defaults.
c = get_config()  # noqa
c.ServerApp.browser = 'open -na "Helium" --args --new-window %s'
c.ServerApp.webbrowser_open_new = 1
