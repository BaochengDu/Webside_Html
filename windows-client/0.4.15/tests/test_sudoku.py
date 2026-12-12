from types import SimpleNamespace
from unittest.mock import Mock
from PySide6.QtCore import Qt
from PySide6.QtTest import QTest
from PySide6.QtWidgets import QApplication, QWidget, QVBoxLayout, QPushButton
from games_panel import install_games
from sudoku_native import LEVELS, LOCAL, NEIGHBORS, conflict_cells, legal_puzzle, local_puzzle, solved


def solutions(board):
    values = list(board)
    out = []
    def visit():
        if len(out) > 1:
            return
        blanks = [i for i, d in enumerate(values) if d == '0']
        if not blanks:
            if solved(values):
                out.append(''.join(values))
            return
        pos, candidates = min(((i, set('123456789') - {values[j] for j in NEIGHBORS[i]}) for i in blanks),
                              key=lambda item: len(item[1]))
        for d in sorted(candidates):
            values[pos] = d
            visit()
        values[pos] = '0'
    visit()
    return out


class App(QWidget):
    def __init__(self):
        super().__init__()
        self.owner = {'username':'fixture'}
        self.requests = []
        self.api = SimpleNamespace(call=self.call, get_private=Mock(return_value=None))
        self.private_get = Mock(return_value=None)
        self.private_put = Mock()
        self.fail = False
        self.layout = QVBoxLayout(self)
        self.setProperty('tongDark', False)

    def call(self, url, query=None, body=None):
        self.requests.append((url, body if body is not None else query))
        if body:
            if body['action'] == 'start':
                if self.fail:
                    raise TimeoutError()
                return {'ticket':'round-ticket','puzzle':LOCAL[body['difficulty']],'best':100}
            return {'status':'ok','best':200}
        return {'rows':[]}

    def job(self, f, done, scope):
        assert scope == 'view'
        try:
            result = f()
        except TimeoutError as e:
            done(None, e)
        else:
            done(result, None)


def main():
    app = QApplication([])
    w = App()
    panel = install_games(w, w.layout)
    panel.settings.clear()
    w.resize(410, 530)
    w.show()
    app.processEvents()
    lobby = panel.entries['sudoku']
    lobby.findChild(QPushButton).click()
    app.processEvents()
    puzzle = panel.sudoku
    assert w.requests[-1] == ('/api/game-rank',{'action':'start','game':'sudoku','difficulty':'easy'})
    assert puzzle.givens == LOCAL['easy'] and len(puzzle.cells) == 81
    assert not puzzle.keypad.isVisible()
    puzzle.keypad_toggle.setChecked(True)
    app.processEvents()
    assert puzzle.keypad.isVisible() and panel.settings.value('sudoku/keypad', False, bool)
    assert not any(q.horizontalScrollBar().maximum() for q in panel.pages['sudoku'].findChildren(__import__('PySide6.QtWidgets', fromlist=['QScrollArea']).QScrollArea))
    pos = puzzle.selected
    given = next(i for i, val in enumerate(puzzle.givens) if val != '0')
    puzzle.select(given)
    QTest.keyClick(puzzle.cells[given], Qt.Key.Key_9)
    assert puzzle.values[given] == puzzle.givens[given]
    puzzle.select(pos)
    compatible = next(i for i in NEIGHBORS[pos] if puzzle.givens[i] != '0')
    QTest.keyClick(puzzle.cells[pos], Qt.Key(int(Qt.Key.Key_0) + int(puzzle.givens[compatible])))
    assert pos in conflict_cells(puzzle.values)
    QTest.keyClick(puzzle.cells[pos], Qt.Key.Key_Backspace)
    assert puzzle.values[pos] == '0'
    QTest.keyClick(puzzle.cells[pos], Qt.Key.Key_Right)
    assert puzzle.selected == min(pos + 1, pos // 9 * 9 + 8)
    puzzle.keypad.findChildren(QPushButton)[3].click()
    if puzzle.givens[puzzle.selected] == '0':
        assert puzzle.values[puzzle.selected] == '4'
    puzzle.difficulty.setCurrentIndex(puzzle.difficulty.findData('medium'))
    puzzle.new_game.click()
    assert puzzle.givens == LOCAL['medium']
    actual = solutions(puzzle.givens)
    assert len(actual) == 1
    for index, digit in enumerate(actual[0]):
        if puzzle.givens[index] == '0':
            puzzle.select(index)
            QTest.keyClick(puzzle.cells[index], Qt.Key(int(Qt.Key.Key_0) + int(digit)))
    assert not puzzle.running
    assert ('/api/game-rank', {'action':'submit','game':'sudoku','ticket':'round-ticket','board':actual[0]}) in w.requests
    assert panel.local_best('sudoku') == 200
    assert '已同步' in panel.sudoku_rank_status.text()
    panel.rank('sudoku')
    assert w.requests[-1] == ('/api/game-rank',{'game':'sudoku'})
    panel.rank_back()
    assert panel.stack.currentWidget() is panel.pages['sudoku']
    w.fail = True
    puzzle.new_game.click()
    assert puzzle.running and legal_puzzle(puzzle.givens)
    assert not panel.round['ticket'] and '仅记录' in panel.sudoku_rank_status.text()
    w.owner = {}
    puzzle.new_game.click()
    assert puzzle.running and not panel.round['ticket']
    panel.leave_game()
    panel.select_game('merge')
    assert panel.stack.currentWidget() is panel.pages['play']
    for level in LEVELS:
        assert len(solutions(local_puzzle(level))) == 1
    print('PASS: native lobby Sudoku, keyboard/keypad, locked clues and duplicates, one ranked submit with solution, leaderboard, offline fallback, and legacy game entry')
if __name__ == '__main__':
    main()
