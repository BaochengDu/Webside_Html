import tempfile,time,unittest
from pathlib import Path
from types import SimpleNamespace
from PySide6.QtWidgets import QApplication,QMainWindow
from PySide6.QtTest import QTest
from update_client import StartupUpdates,UpdateError
APP=QApplication([])
def spin(want,limit=950):
 for _ in range(limit//10):
  if want():return
  QTest.qWait(10)
 assert want(), 'deadline'
class Smoke(unittest.TestCase):
 def case(self,check,stage=lambda _:None,spawn=lambda *_:None,**kwargs):
  made=[]
  def create():
   win=QMainWindow();win.show();made.append(win);return win
  s=StartupUpdates(APP,Path.cwd(),'0.4.0',create,check=check,stage=stage,spawn=spawn,
                   wait_ms=kwargs.get('wait_ms',150),hide_ms=15,download_ms=kwargs.get('download_ms',650))
  self.addCleanup(lambda:[win.close() for win in made])
  self.addCleanup(s.cleanup_progress)
  s.begin()
  return s,made
 def test_no_update_opens_directly(self):
  s,w=self.case(lambda:None)
  spin(lambda:w)
  self.assertEqual(s.state,'opened');self.assertFalse(s.progress)
 def test_slow_check_does_not_start_install_after_window_opens(self):
  stages=[]
  def late():
   time.sleep(.15);return SimpleNamespace(version='0.4.1')
  s,w=self.case(late,lambda n:stages.append(n),wait_ms=30)
  spin(lambda:w)
  QTest.qWait(220)
  self.assertEqual(stages,[]);self.assertEqual(s.state,'opened')
 def test_signed_candidate_shows_small_window_and_hides_after_grace(self):
  temp=Path(tempfile.mkdtemp())
  installs=[]
  def stage(_):
   time.sleep(.09);return temp
  s,w=self.case(lambda:SimpleNamespace(version='0.4.1'),stage,lambda n,tx:installs.append((n.version,tx)))
  spin(lambda:s.progress and s.progress.can_hide)
  self.assertFalse(w);self.assertTrue(s.progress.hide_button.isEnabled())
  s.hide_progress()
  spin(lambda:installs)
  self.assertEqual(s.state,'installing');self.assertEqual(installs,[('0.4.1',temp)])
  temp.rmdir()
 def test_verification_failure_opens_previous_app(self):
  def stage(_):raise UpdateError('verification test')
  s,w=self.case(lambda:SimpleNamespace(version='0.4.1'),stage)
  spin(lambda:w)
  self.assertEqual(s.state,'opened');self.assertIn('旧版',w[0].statusBar().currentMessage())
 def test_action_to_use_old_version_discards_late_staged_files(self):
  temp=Path(tempfile.mkdtemp())
  def stage(_):
   time.sleep(.14);return temp
  installs=[]
  s,w=self.case(lambda:SimpleNamespace(version='0.4.1'),stage,lambda *a:installs.append(a))
  spin(lambda:s.progress)
  s.open_old()
  spin(lambda:not temp.exists())
  self.assertEqual(installs,[]);self.assertEqual(s.state,'opened')
if __name__=='__main__':unittest.main()
