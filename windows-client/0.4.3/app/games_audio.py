"""Generate and mix the website arcade tones with native Qt audio."""
import array
import math
import tempfile
import wave
from pathlib import Path
from PySide6.QtCore import QUrl
from PySide6.QtMultimedia import QSoundEffect
from functools import lru_cache

RATE=22050
SFX={
    'shoot':(640,950,.09,.036,False), 'hit':(460,200,.14,.05,True),
    'damage':(300,100,.28,.06,True),'power':(420,840,.3,.07,False),
    'end':(200,80,.7,.08,False),
}

def tone(start,end,secs,volume,triangle=False):
    n=int(secs*RATE)
    phase=0
    values=array.array('h')
    for i in range(n):
        f=i/n;phase+=(start*(end/start)**f)/RATE
        sample=math.sin(2*math.pi*phase)
        if triangle:sample=2/math.pi*math.asin(sample)
        values.append(int(32766*volume*sample*(.001/volume)**f*min(1,i/48)))
    return values

@lru_cache(maxsize=6)
def pcm(name):
    if name!='music':return tone(*SFX[name])
    values=array.array('h')
    for note in (220,262,330,294,196,247,294,330):
        segment=tone(note,note,.22,.025)
        values.extend(segment)
        values.extend([0]*(int(RATE*.40)-len(segment)))
    return values


class ArcadeSound:
    def __init__(self):
        self.enabled=self.music_enabled=True
        self.effects={}
        self.folder=None

    def preload(self):
        if self.folder is not None:return
        try:
            self.folder=tempfile.TemporaryDirectory(prefix='tongchat-arcade-')
            for name in ('music',*SFX):
                path=Path(self.folder.name)/(name+'.wav')
                with wave.open(str(path),'wb') as out:
                    out.setnchannels(1);out.setsampwidth(2);out.setframerate(RATE)
                    out.writeframes(pcm(name).tobytes())
                effect=QSoundEffect()
                effect.setSource(QUrl.fromLocalFile(str(path)))
                if name=='music':effect.setLoopCount(QSoundEffect.Infinite.value)
                self.effects[name]=effect
        except (OSError, RuntimeError):pass

    def play(self,name):
        if (name=='music' and not self.music_enabled) or (name!='music' and not self.enabled):return
        self.preload()
        if name in self.effects:
            self.effects[name].play()

    def stop(self):
        for effect in self.effects.values():
            try:effect.stop()
            except RuntimeError:pass

    def close(self,*_):
        self.stop()
        for effect in self.effects.values():
            try:effect.setSource(QUrl())
            except RuntimeError:pass
        self.effects.clear()
        if self.folder is not None:
            try:self.folder.cleanup()
            except OSError:pass
            self.folder=None
