"""Native Sudoku board. Ranked puzzles are issued by the shared game API."""
from random import SystemRandom

from PySide6.QtCore import QEvent, Qt, Signal
from PySide6.QtWidgets import (
    QCheckBox, QComboBox, QFrame, QGridLayout, QHBoxLayout, QLabel,
    QPushButton, QVBoxLayout, QWidget,
)

LEVELS = {'easy': ('简单', 100), 'medium': ('普通', 200), 'hard': ('困难', 300)}
LOCAL = {
    'easy': '530070000600195000098000060800060003400803001700020006060000280000419005000080079',
    'medium': '200080300060070084030500209000105408000000000402706000301007040720040060004010003',
    'hard': '800000000003600000070090200050007000000045700000100030001000068008500010090000400',
}
ROWS = tuple(tuple(r * 9 + c for c in range(9)) for r in range(9))
COLS = tuple(tuple(r * 9 + c for r in range(9)) for c in range(9))
BOXES = tuple(tuple((r + i) * 9 + c + j for i in range(3) for j in range(3))
              for r in (0, 3, 6) for c in (0, 3, 6))
UNITS = ROWS + COLS + BOXES
NEIGHBORS = tuple(frozenset().union(*(unit for unit in UNITS if n in unit)) for n in range(81))


def local_puzzle(level):
    """Apply Sudoku-preserving transformations to a uniquely solvable clue set."""
    rng = SystemRandom()
    symbols = list('123456789')
    rng.shuffle(symbols)
    digits = '0' + ''.join(symbols)
    board = LOCAL[level]
    def axes():
        return [band * 3 + i for band in rng.sample(range(3), 3) for i in rng.sample(range(3), 3)]
    rows, cols = axes(), axes()
    flip = rng.choice((False, True))
    return ''.join(digits[int(board[(c * 9 + r) if flip else (r * 9 + c)])] for r in rows for c in cols)


def legal_puzzle(value):
    if not isinstance(value, str) or len(value) != 81 or '0' not in value:
        return False
    if not any(ch != '0' for ch in value) or any(ch not in '0123456789' for ch in value):
        return False
    return all(len(givens := [value[i] for i in group if value[i] != '0']) == len(set(givens))
               for group in UNITS)


def solved(values):
    return all({values[i] for i in group} == set('123456789') for group in UNITS)


def conflict_cells(values):
    conflicts = set()
    for group in UNITS:
        seen = {}
        for i in group:
            v = values[i]
            if v == '0':
                continue
            if v in seen:
                conflicts.update((seen[v], i))
            else:
                seen[v] = i
    return conflicts


class SudokuPanel(QWidget):
    start_requested = Signal()
    completed = Signal(str, int)

    def __init__(self, settings, dark=False):
        super().__init__()
        self.settings = settings
        self.running = False
        self.paused = False  # Untimed: visiting the rankings never changes the board.
        self.level = 'easy'
        self.givens = '0' * 81
        self.values = list(self.givens)
        self.selected = 0
        self.cells = []
        self.setObjectName('SudokuPanel')
        root = QVBoxLayout(self)
        root.setContentsMargins(4, 4, 4, 4)
        root.setSpacing(9)
        controls = QHBoxLayout()
        self.difficulty = QComboBox()
        self.difficulty.setAccessibleName('数独难度')
        for key, (caption, points) in LEVELS.items():
            self.difficulty.addItem(f'{caption} · {points} 分', key)
        self.difficulty.setCurrentIndex(max(0, self.difficulty.findData(settings.value('sudoku/difficulty', 'easy'))))
        controls.addWidget(self.difficulty)
        controls.addStretch()
        self.keypad_toggle = QCheckBox('屏幕数字键')
        self.keypad_toggle.setChecked(settings.value('sudoku/keypad', False, bool))
        controls.addWidget(self.keypad_toggle)
        self.new_game = QPushButton('开始新局')
        self.new_game.setObjectName('ArcGo')
        self.new_game.clicked.connect(lambda: self.start_requested.emit())
        controls.addWidget(self.new_game)
        root.addLayout(controls)

        help_text = QLabel('选中格子后按 1–9 填数，方向键移动，退格清除。')
        help_text.setObjectName('ArcDescription')
        help_text.setWordWrap(True)
        root.addWidget(help_text)
        board = QFrame()
        board.setObjectName('SudokuBoard')
        board_layout = QGridLayout(board)
        board_layout.setSpacing(2)
        board_layout.setContentsMargins(5, 5, 5, 5)
        # Separate boxes by a stronger border, not by drawn lines across cells.
        subgrids = []
        for box in range(9):
            area = QFrame()
            area.setObjectName('SudokuBox')
            grid = QGridLayout(area)
            grid.setContentsMargins(1, 1, 1, 1)
            grid.setSpacing(1)
            board_layout.addWidget(area, box // 3, box % 3)
            subgrids.append(grid)
        for i in range(81):
            r, c = divmod(i, 9)
            cell = QPushButton()
            cell.setObjectName('SudokuCell')
            cell.setFixedSize(32, 32)
            cell.clicked.connect(lambda _=False, n=i: self.select(n))
            cell.setProperty('cellIndex', i)
            cell.installEventFilter(self)
            subgrids[r // 3 * 3 + c // 3].addWidget(cell, r % 3, c % 3)
            self.cells.append(cell)
        root.addWidget(board, 0, Qt.AlignmentFlag.AlignHCenter)
        self.keypad = QWidget()
        key_row = QGridLayout(self.keypad)
        key_row.setSpacing(5)
        key_row.setContentsMargins(0, 0, 0, 0)
        for i, caption in enumerate(list('123456789') + ['清除']):
            key = QPushButton(caption)
            key.setMinimumWidth(28)
            key.setObjectName('SudokuPadKey')
            key.clicked.connect(lambda _=False, digit=str(i + 1) if i < 9 else '0': self.enter(digit))
            key.installEventFilter(self)
            key_row.addWidget(key, i // 5, i % 5)
        root.addWidget(self.keypad)
        self.set_keypad(self.keypad_toggle.isChecked())
        self.keypad_toggle.toggled.connect(self.set_keypad)
        self.status = QLabel('选好难度，点击「开始新局」。')
        self.status.setObjectName('ArcPlayLabel')
        self.status.setWordWrap(True)
        root.addWidget(self.status)
        self.apply_visual_theme(dark)
        self.update_cells()

    def apply_visual_theme(self, dark):
        if dark:
            shell, box, cell, text, given, user, peer, same, selected, ink, wrong, wrong_ink, disabled = (
                '#45345d', '#584173', '#2d233c', '#faefff', '#47375a', '#dfbaff',
                '#3a2c4d', '#503766', '#c4a0fd', '#221735', '#663852', '#ffdae6', '#514266')
        else:
            shell, box, cell, text, given, user, peer, same, selected, ink, wrong, wrong_ink, disabled = (
                '#c8b3e3', '#cfb9e7', '#fffaff', '#281943', '#eee6f7', '#53258d',
                '#f3eafb', '#e8d7f7', '#7242b2', '#ffffff', '#ffe0e9', '#852348', '#ede7f2')
        self.setStyleSheet(f"""
            QFrame#SudokuBoard {{background:{shell};border-radius:10px}}
            QFrame#SudokuBox {{background:{box};border-radius:3px}}
            QPushButton#SudokuCell {{background:{cell};color:{user};border:1px solid transparent;
                                    border-radius:4px;padding:0;font-size:16px;font-weight:600}}
            QPushButton#SudokuCell[tone="peer"] {{background:{peer}}}
            QPushButton#SudokuCell[given="true"] {{color:{text};background:{given};font-weight:850}}
            QPushButton#SudokuCell[tone="same"] {{background:{same}}}
            QPushButton#SudokuCell[tone="wrong"] {{background:{wrong};color:{wrong_ink}}}
            QPushButton#SudokuCell[tone="picked"] {{background:{selected};color:{ink}}}
            QPushButton#SudokuCell[tone="pickedWrong"] {{background:{wrong};color:{wrong_ink};border:2px solid {selected}}}
            QPushButton#SudokuCell:focus {{border:1px solid {user}}}
            QPushButton#SudokuPadKey {{padding:4px;background:{cell};color:{text};border:1px solid {box};border-radius:7px}}
            QPushButton#SudokuPadKey:hover {{background:{peer}}}
            QPushButton#SudokuPadKey:disabled {{background:{disabled}}}
        """)

    def set_keypad(self, show):
        self.keypad.setVisible(show)
        self.settings.setValue('sudoku/keypad', bool(show))

    def selected_difficulty(self):
        return self.difficulty.currentData() or 'easy'

    def prepare(self, level):
        self.cancel()
        self.level = level
        self.settings.setValue('sudoku/difficulty', level)
        self.givens = '0' * 81
        self.values = list(self.givens)
        self.selected = 0
        self.difficulty.setEnabled(False)
        self.new_game.setEnabled(False)
        self.keypad.setEnabled(False)
        self.status.setText('正在准备新局…')
        self.update_cells()

    def start(self, puzzle, online):
        if not legal_puzzle(puzzle):
            puzzle = local_puzzle(self.level)
            online = False
        self.running = True
        self.givens = puzzle
        self.values = list(puzzle)
        self.selected = self.givens.index('0')
        self.new_game.setEnabled(True)
        self.new_game.setText('重开')
        self.difficulty.setEnabled(True)
        self.keypad.setEnabled(True)
        self.status.setText('每行、每列和每个九宫格都要包含 1–9。'
                            if online else '本局为本机练习，不计入站内排名。')
        self.cells[self.selected].setFocus()
        self.update_cells()

    def cancel(self):
        self.running = False
        self.new_game.setEnabled(True)
        self.difficulty.setEnabled(True)
        self.keypad.setEnabled(False)

    def toggle_pause(self):
        pass

    def select(self, n):
        self.selected = n
        self.cells[n].setFocus(Qt.FocusReason.OtherFocusReason)
        self.update_cells()

    def enter(self, digit):
        if not self.running or self.givens[self.selected] != '0':
            return
        self.values[self.selected] = digit
        self.update_cells()
        if '0' not in self.values and solved(self.values):
            self.running = False
            self.keypad.setEnabled(False)
            score = LEVELS[self.level][1]
            self.status.setText(f'解题成功！本局 {score} 分。')
            self.completed.emit(''.join(self.values), score)

    def update_cells(self):
        related = NEIGHBORS[self.selected]
        selected_value = self.values[self.selected]
        conflicts = conflict_cells(self.values)
        for i, cell in enumerate(self.cells):
            value = self.values[i]
            s = value if value != '0' else ''
            if cell.text() != s:
                cell.setText(s)
            given = self.givens[i] != '0'
            tone = (('pickedWrong' if i in conflicts else 'picked') if i == self.selected
                    else 'wrong' if i in conflicts else 'same' if selected_value != '0' and value == selected_value
                    else 'peer' if i in related else '')
            if cell.property('given') != given or cell.property('tone') != tone:
                cell.setProperty('given', given)
                cell.setProperty('tone', tone)
                cell.style().unpolish(cell)
                cell.style().polish(cell)
                cell.update()
            cell.setAccessibleName(f'第 {i // 9 + 1} 行，第 {i % 9 + 1} 列，'
                                   + ('题目数字 ' if given else '') + (s or '空白')
                                   + ('，与其他格重复' if i in conflicts else ''))

    def eventFilter(self, target, e):
        if e.type() == QEvent.Type.FocusIn and target.property('cellIndex') is not None:
            n = target.property('cellIndex')
            if n != self.selected:
                self.selected = n
                self.update_cells()
        if e.type() == QEvent.Type.KeyPress:
            if e.modifiers() & (Qt.KeyboardModifier.ControlModifier | Qt.KeyboardModifier.AltModifier |
                                Qt.KeyboardModifier.MetaModifier):
                return super().eventFilter(target, e)
            if e.text() in tuple('123456789'):
                self.enter(e.text())
                return True
            if e.key() in (Qt.Key.Key_Backspace, Qt.Key.Key_Delete, Qt.Key.Key_0):
                self.enter('0')
                return True
            r, c = divmod(self.selected, 9)
            directions = {Qt.Key.Key_Left: (0, -1), Qt.Key.Key_Right: (0, 1),
                          Qt.Key.Key_Up: (-1, 0), Qt.Key.Key_Down: (1, 0)}
            if e.key() in directions:
                dr, dc = directions[e.key()]
                self.select(max(0, min(8, r + dr)) * 9 + max(0, min(8, c + dc)))
                return True
        return super().eventFilter(target, e)
