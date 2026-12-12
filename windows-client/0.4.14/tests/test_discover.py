import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch
from PIL import Image, ImageDraw
from pypdf import PdfReader,PdfWriter
from PySide6.QtWidgets import QApplication, QComboBox, QPushButton, QTabWidget, QScrollArea, QTextEdit, QTableWidget
import main,media_tools,subtitles_native,minutes_native
from discover_chrome import Columns
from games_panel import ArcadePanel
from pdf_previews import PreviewList

def find_btn(view, part):
    hits=[b for b in view.findChildren(QPushButton) if b.isVisible() and part in b.text()]
    assert len(hits)==1, (part,[b.text() for b in hits])
    return hits[0]

def pump(app):
    for _ in range(4):app.processEvents()

def main_test():
    qt=QApplication([])
    app=main.App(autoplay=False)
    app._force_exit=True
    app.show();app.switch('discover')
    with TemporaryDirectory() as d:
        folder=Path(d)
        photo=folder/'sample.jpg';photo2=folder/'next.jpg'
        for i,path in enumerate([photo,photo2]):
            im=Image.new('RGB',(360,300),'#302d50');draw=ImageDraw.Draw(im)
            draw.rectangle((42,23,310,266),fill='white',outline='black')
            draw.text((60,80+i*5),'Example page',fill='black');im.save(path)
        p1,p2=[folder/f'{n}.pdf' for n in (1,2)]
        for path in (p1,p2):
            pdf=PdfWriter();pdf.add_blank_page(200,300);pdf.write(path)
        app.open_tool(1);pump(qt)
        assert next(w for w in app.findChildren(Columns) if w.isVisible()).wide
        assert not find_btn(app,'处理并导出').isEnabled()
        with patch.object(media_tools.QFileDialog,'getOpenFileNames',return_value=([str(photo)],'')):
            find_btn(app,'选择图片').click()
        p=next(w for w in app.findChildren(media_tools.Preview) if w.isVisible());assert not p.img.isNull()
        out=folder/'edited.jpg'
        with patch.object(media_tools.QFileDialog,'getSaveFileName',return_value=(str(out),'')):
            find_btn(app,'处理并导出').click()
        assert out.exists()
        find_btn(app,'清空').click();assert p.img.isNull()
        app.resize(835,545);pump(qt)
        assert not next(w for w in app.findChildren(Columns) if w.isVisible()).wide
        app.resize(1250,805);pump(qt)
        tabs=app.findChild(QTabWidget);tabs.setCurrentIndex(1);pump(qt)
        with patch.object(media_tools.QFileDialog,'getOpenFileName',return_value=(str(photo),'')):
            find_btn(app,'选择人像').click()
        assert find_btn(app,'电子照').isEnabled()
        out=folder/'portrait.jpg'
        with patch.object(media_tools.QFileDialog,'getSaveFileName',return_value=(str(out),'')):
            find_btn(app,'电子照').click()
        assert out.exists()
        app.open_tool(3);pump(qt)
        assert not find_btn(app,'全部导出 PDF').isEnabled()
        with patch.object(media_tools.QFileDialog,'getOpenFileNames',return_value=([str(photo),str(photo2)],'')):
            find_btn(app,'选择照片').click()
        assert find_btn(app,'全部导出 PDF').isEnabled()
        find_btn(app,'下移').click()
        out=folder/'scan.pdf'
        with patch.object(media_tools.QFileDialog,'getSaveFileName',return_value=(str(out),'')):
            find_btn(app,'全部导出 PDF').click()
        assert len(PdfReader(out).pages)==2
        app.open_tool(2);pump(qt)
        with patch.object(media_tools.QFileDialog,'getOpenFileNames',return_value=([str(p1),str(p2)],'')):
            find_btn(app,'选择文件').click()
        assert [o.count() for o in app.findChildren(PreviewList) if o.isVisible()]==[2,2]
        out=folder/'merged.pdf'
        with patch.object(media_tools.QFileDialog,'getSaveFileName',return_value=(str(out),'')):
            find_btn(app,'导出结果').click()
        assert len(PdfReader(out).pages)==2
        app.open_tool(4);pump(qt)
        studio=app.findChild(subtitles_native.SubtitleStudio)
        srt=folder/'preview.srt';srt.write_text('1\n00:00:00,000 --> 00:00:01,500\n第一行\n',encoding='utf8')
        with patch.object(subtitles_native.QFileDialog,'getOpenFileName',return_value=(str(srt),'')):
            studio.import_zh.click()
        assert studio.table.rowCount()==1
        app.open_tool(5);pump(qt)
        arcade=app.findChild(ArcadePanel)
        assert len(arcade.entries)==5
        app.setProperty('tongDark',True);assert '#241d30' in arcade.styleSheet()
        arcade.select_game('merge');assert arcade.stack.currentWidget() is arcade.pages['play']
        app.open_tool(6);pump(qt)
        lines=[w for w in app.findChildren(QTextEdit) if w.isVisible()]
        assert len(lines)==3
        price=find_btn(app,'获取纪要报价');assert not price.isEnabled()
        lines[0].setPlainText('测试逐字稿');assert price.isEnabled()
        for theme in ('light','dark'):
            app.settings.setValue('theme',theme);app.apply_theme()
            for n in range(1,7):
                app.open_tool(n);pump(qt)
                assert not any(s.horizontalScrollBar().maximum() for s in app.right.findChildren(QScrollArea) if s.isVisible()), (theme,n)
    app.pool.waitForDone(2000)
    print('PASS: all Discover tools, image and portrait exports, scan and merge PDF, SRT import, Arcade switch/theme, minutes draft')
if __name__=='__main__':main_test()
