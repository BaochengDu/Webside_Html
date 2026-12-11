"""Dispatch to Qt-only discover tools, with no embedded site."""
def install(app,n,layout):
    if n in (1,2,3):
        from media_tools import install_media
        install_media(app,n,layout)
    elif n==4:
        from subtitles_native import subtitle_ui
        subtitle_ui(app,layout)
    elif n==5:
        from games_panel import install_games
        install_games(app,layout)
