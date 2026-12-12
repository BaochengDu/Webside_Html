"""Qt Widgets components for contacts, AI portraits and Moments."""
import re
import unicodedata
import zlib
from functools import lru_cache
from pathlib import Path
from native_ui import button, cropped, icon, wrap, name, QIcon, Qt, QSize, QHBoxLayout
from photo_viewer import PhotoDialog
from shiboken6 import isValid
from win_chat import Spinner, image_from, save_photo

from assets import DRAW

DRAW.update({
    'social_star': 'M12 1 L15 8 L23 12 L15 16 L12 23 L9 16 L1 12 L9 8 Z',
    'social_bell': 'M8 20 H16 M5 17 H19 C16 14 17 8 15 6 C13 4 11 4 9 6 C7 8 8 14 5 17 Z M12 3 V5',
    'social_refresh': 'M21 7 V12 H16 M21 12 C21 4 12 1 6 5 C1 8 2 17 8 21 C13 24 19 21 21 17',
    'social_compose': 'M5 5 H12 M5 5 V21 H21 V14 M10 16 L11 12 L20 3 L23 6 L14 15 Z'
})

ASSETS = Path(__file__).resolve().parent

@lru_cache(maxsize=1)
def _romanized_chars():
    try:
        text = zlib.decompress((ASSETS / 'pinyin.bin').read_bytes()).decode('utf-8')
        return {line[0]: line[1:] for line in text.splitlines() if line}
    except (OSError, ValueError, zlib.error):
        return {}

@lru_cache(maxsize=2048)
def contact_sort_key(display):
    """Return group then a stable romanized sort key (unknown scripts go under #)."""
    dictionary = _romanized_chars()
    pieces = []
    for c in display.strip():
        p = dictionary.get(c)
        if p:
            pieces.append(p)
        else:
            pieces.append(''.join(x for x in unicodedata.normalize('NFKD', c.casefold())
                                  if not unicodedata.combining(x)))
    text = ''.join(pieces).strip()
    match = re.match(r'[a-z]', text, re.ASCII)
    group = match.group().upper() if match else '#'
    return (group == '#', group, text, display)

def ai_portrait(app, peer, size=46, callback=None):
    if not hasattr(app, '_ai_avatars'):
        app._ai_avatars = {}
    key = (peer, size)
    if key not in app._ai_avatars:
        if peer == 'avatar':
            try:
                app._ai_avatars[key] = cropped((ASSETS / 'bowen_avatar.jpg').read_bytes(), size)
            except OSError:
                app._ai_avatars[key] = QIcon()
        else:
            app._ai_avatars[key] = icon('social_star', size, '#24193d')
    avatar = button('✦', callback or (lambda: None),'Avatar')
    avatar.setFixedSize(size,size)
    avatar.setAccessibleName('网站客服头像' if peer=='support' else 'Bowen 分身头像')
    if peer == 'support':
        avatar.setStyleSheet('background:#ffe58b; border:0; color:#24193d; border-radius:10px;')
    if not callback:
        avatar.setCursor(Qt.CursorShape.ArrowCursor)
    app.face(avatar,app._ai_avatars[key],min(size,round(size*.64)) if peer=='support' else size)
    return avatar

def moment_photo(app, photo, max_width=410, max_height=215):
    """Render the small tile; allow original downloads only on explicit open."""
    photo_id = photo.get('id')
    thumb_raw = None
    def image(thumb):
        params = {'photo':photo_id}
        if thumb:
            params['thumb'] = 1
        return app.api.call('/api/friend-media',params,raw=True)
    def open_image():
        def fetch(variant, callback, user_action):
            if variant != 'get' or not user_action:
                # The row has already requested its thumbnail. No duplicate fetch.
                return
            delivered = False
            def done(raw, err):
                nonlocal delivered
                if delivered or not isValid(dialog):
                    return
                delivered = True
                callback(raw, err)
            app.cached_job('image:moment:'+photo_id,lambda:image(False),done)
        dialog = PhotoDialog(
            app, cached_thumb=lambda: thumb_raw, fetch=fetch, decode=image_from,
            save=lambda parent, raw: save_photo(parent, raw, photo_id), spinner_factory=Spinner)
        dialog.setModal(True)
        dialog.show()
    g = button('查看照片',open_image,'Action')
    g.setAccessibleName('打开朋友圈照片')
    if not isinstance(photo_id,str):
        g.setEnabled(False)
        return g
    def show(raw,e):
        nonlocal thumb_raw
        if e:
            return
        pix = image_from(raw)
        if not pix.isNull():
            thumb_raw = raw
            pix = pix.scaled(max_width,max_height,Qt.AspectRatioMode.KeepAspectRatio,
                             Qt.TransformationMode.SmoothTransformation)
            g.setIcon(QIcon(pix))
            g.setIconSize(pix.size())
            g.setText('')
    app.cached_job('thumb:moment:'+photo_id,lambda:image(True),show)
    return g

def moment_comment(app, parent, rows, layout):
    while layout.count():
        item=layout.takeAt(0)
        w=item.widget()
        if w:
            w.hide()
            w.deleteLater()
    for r in rows[:2]:
        key=r.get('username')
        line, row = parent('CommentLine', QHBoxLayout)
        row.setContentsMargins(7,3,7,3)
        row.setSpacing(4)
        nick = button(name(r)+'：',lambda h=key: app.open_profile(h),'Row')
        row.addWidget(nick,0,Qt.AlignmentFlag.AlignTop)
        row.addWidget(wrap(r.get('body','')),1)
        layout.addWidget(line)
