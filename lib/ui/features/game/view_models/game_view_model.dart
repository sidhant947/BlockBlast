import 'dart:async';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:blockblast/data/repositories/progress_repository.dart';
import 'package:blockblast/domain/models/game_level.dart';
import 'package:blockblast/domain/use_cases/block_blast_rules.dart';
import 'package:blockblast/domain/use_cases/level_generator.dart';

class GameViewModelState {
  final GameLevel? level;
  final List<List<int>> board;
  final List<BlockShape?> availablePieces;
  final List<int> pieceColors;
  final int score;
  final int comboCount;
  final int totalClears;
  final int remainingFrozen;
  final int remainingGems;
  final bool isComplete;
  final bool isGameOver;
  final bool isLoading;
  final bool isRandomMode;
  final String? randomDifficulty;
  final String? error;
  final int highestScore;

  final int lastClearedLines;
  final int lastMoveScore;
  final double? lastDropRow;
  final double? lastDropCol;
  final bool isAllClear;

  final Set<int> clearingRows;
  final Set<int> clearingCols;
  final bool isAnimating;
  final bool canUndo;

  GameViewModelState({
    this.level,
    this.board = const [],
    this.availablePieces = const [],
    this.pieceColors = const [],
    this.score = 0,
    this.comboCount = 0,
    this.totalClears = 0,
    this.remainingFrozen = 0,
    this.remainingGems = 0,
    this.isComplete = false,
    this.isGameOver = false,
    this.isLoading = false,
    this.isRandomMode = false,
    this.randomDifficulty,
    this.error,
    this.lastClearedLines = 0,
    this.lastMoveScore = 0,
    this.lastDropRow,
    this.lastDropCol,
    this.isAllClear = false,
    this.clearingRows = const {},
    this.clearingCols = const {},
    this.isAnimating = false,
    this.highestScore = 0,
    this.canUndo = false,
  });

  GameViewModelState copyWith({
    GameLevel? level,
    List<List<int>>? board,
    List<BlockShape?>? availablePieces,
    List<int>? pieceColors,
    int? score,
    int? comboCount,
    int? totalClears,
    int? remainingFrozen,
    int? remainingGems,
    bool? isComplete,
    bool? isGameOver,
    bool? isLoading,
    bool? isRandomMode,
    String? randomDifficulty,
    String? error,
    int? lastClearedLines,
    int? lastMoveScore,
    double? lastDropRow,
    double? lastDropCol,
    bool? isAllClear,
    Set<int>? clearingRows,
    Set<int>? clearingCols,
    bool? isAnimating,
    int? highestScore,
    bool? canUndo,
  }) {
    return GameViewModelState(
      level: level ?? this.level,
      board: board ?? this.board,
      availablePieces: availablePieces ?? this.availablePieces,
      pieceColors: pieceColors ?? this.pieceColors,
      score: score ?? this.score,
      comboCount: comboCount ?? this.comboCount,
      totalClears: totalClears ?? this.totalClears,
      remainingFrozen: remainingFrozen ?? this.remainingFrozen,
      remainingGems: remainingGems ?? this.remainingGems,
      isComplete: isComplete ?? this.isComplete,
      isGameOver: isGameOver ?? this.isGameOver,
      isLoading: isLoading ?? this.isLoading,
      isRandomMode: isRandomMode ?? this.isRandomMode,
      randomDifficulty: randomDifficulty ?? this.randomDifficulty,
      error: error,
      lastClearedLines: lastClearedLines ?? this.lastClearedLines,
      lastMoveScore: lastMoveScore ?? this.lastMoveScore,
      lastDropRow: lastDropRow ?? this.lastDropRow,
      lastDropCol: lastDropCol ?? this.lastDropCol,
      isAllClear: isAllClear ?? this.isAllClear,
      clearingRows: clearingRows ?? this.clearingRows,
      clearingCols: clearingCols ?? this.clearingCols,
      isAnimating: isAnimating ?? this.isAnimating,
      highestScore: highestScore ?? this.highestScore,
      canUndo: canUndo ?? this.canUndo,
    );
  }
}

class GameViewModel extends StateNotifier<GameViewModelState> {
  GameViewModel({
    required this.progressRepository,
    required this.levelGenerator,
  }) : super(GameViewModelState());

  final ProgressRepository progressRepository;
  final LevelGenerator levelGenerator;

  final List<GameViewModelState> _previousStates = [];
  Timer? _clearTimer;
  Timer? _animTimer;

  Future<void> loadLevel(int levelNumber) async {
    state = state.copyWith(isLoading: true);
    try {
      final progress = await progressRepository.getProgress();
      final level = levelGenerator.generate(levelNumber);
      _setupLevel(level, isRandom: false, highestScore: progress.highestScore);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Failed to load level: $e');
    }
  }

  Future<void> loadRandomLevel(String difficulty, {int gridSize = 8}) async {
    state = state.copyWith(isLoading: true);
    try {
      final progress = await progressRepository.getProgress();
      final seed = DateTime.now().millisecondsSinceEpoch;
      final level = levelGenerator.generateRandom(gridSize: gridSize, seed: seed);
      _setupLevel(level, isRandom: true, difficulty: difficulty, highestScore: progress.endlessHighestScore);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Failed to generate level: $e');
    }
  }

  void _setupLevel(
    GameLevel level, {
    required bool isRandom,
    String? difficulty,
    int highestScore = 0,
  }) {
    final board = List.generate(
      level.gridSize,
      (r) => List<int>.from(level.initialGrid[r]),
    );

    int frozen = 0;
    int gems = 0;
    for (int r = 0; r < level.gridSize; r++) {
      for (int c = 0; c < level.gridSize; c++) {
        if (board[r][c] == 9) frozen++;
        if (board[r][c] == 10) gems++;
      }
    }

    final pieces = _generateSolvable3Pieces(board);
    final colors = _generate3Colors();

    _previousStates.clear();
    _clearTimer?.cancel();
    _animTimer?.cancel();

    state = GameViewModelState(
      level: level,
      board: board,
      availablePieces: pieces,
      pieceColors: colors,
      score: 0,
      comboCount: 0,
      totalClears: 0,
      remainingFrozen: frozen,
      remainingGems: gems,
      isComplete: false,
      isGameOver: false,
      isLoading: false,
      isRandomMode: isRandom,
      randomDifficulty: difficulty,
      highestScore: highestScore,
      canUndo: false,
    );
  }

  List<BlockShape> _generateSolvable3Pieces(List<List<int>> currentBoard) {
    final random = Random();
    for (int attempt = 0; attempt < 50; attempt++) {
      final pieces = List.generate(3, (_) {
        return BlockShape.allShapes[random.nextInt(BlockShape.allShapes.length)];
      });
      if (BlockBlastRules.canSolvePieces(currentBoard, pieces)) {
        return pieces;
      }
    }
    final fallbackShapes = [
      BlockShape.single,
      BlockShape.line2H,
      BlockShape.line2V,
      BlockShape.square2x2,
      BlockShape.line3H,
      BlockShape.line3V,
    ];
    for (int attempt = 0; attempt < 50; attempt++) {
      final pieces = List.generate(3, (_) {
        return fallbackShapes[random.nextInt(fallbackShapes.length)];
      });
      if (BlockBlastRules.canSolvePieces(currentBoard, pieces)) {
        return pieces;
      }
    }
    return [BlockShape.single, BlockShape.line2H, BlockShape.line2V];
  }

  List<int> _generate3Colors() {
    final random = Random();
    return List.generate(3, (_) => random.nextInt(8));
  }

  bool placePiece(int pieceIndex, int startRow, int startCol) {
    if (state.isComplete || state.isGameOver || state.isAnimating) return false;
    final piece = state.availablePieces[pieceIndex];
    if (piece == null) return false;

    if (!BlockBlastRules.canPlacePiece(state.board, piece, startRow, startCol)) {
      return false;
    }

    _previousStates.add(state);
    if (_previousStates.length > 2) {
      _previousStates.removeAt(0);
    }

    final newBoard = List.generate(
      state.board.length,
      (r) => List<int>.from(state.board[r]),
    );

    final colorIdx = state.pieceColors[pieceIndex] + 1;
    int placedBlocks = 0;

    for (int r = 0; r < piece.rows; r++) {
      for (int c = 0; c < piece.cols; c++) {
        if (piece.matrix[r][c] == 1) {
          newBoard[startRow + r][startCol + c] = colorIdx;
          placedBlocks++;
        }
      }
    }

    final completedRows = BlockBlastRules.getCompletedRows(newBoard);
    final completedCols = BlockBlastRules.getCompletedCols(newBoard);

    final clearedLines = completedRows.length + completedCols.length;
    int currentCombo = state.comboCount;

    if (clearedLines > 0) {
      currentCombo += 1;
    } else {
      currentCombo = 0;
    }

    final linePoints = clearedLines * 100 * (1 + clearedLines ~/ 2);
    final comboBonus = currentCombo * 50;
    final moveScore = placedBlocks * 10 + linePoints + comboBonus;
    final newScore = state.score + moveScore;
    final dropRow = startRow + piece.rows / 2;
    final dropCol = startCol + piece.cols / 2;

    final newPieces = List<BlockShape?>.from(state.availablePieces);
    newPieces[pieceIndex] = null;
    final newPieceColors = List<int>.from(state.pieceColors);

    final newTotalClears = state.totalClears + clearedLines;
    final intermediateHighest = newScore > state.highestScore ? newScore : state.highestScore;
    if (state.isRandomMode && intermediateHighest > state.highestScore) {
      progressRepository.saveEndlessHighScore(intermediateHighest);
    }

    if (clearedLines > 0) {
      state = state.copyWith(
        board: newBoard,
        availablePieces: newPieces,
        pieceColors: newPieceColors,
        score: newScore,
        highestScore: intermediateHighest,
        comboCount: currentCombo,
        totalClears: newTotalClears,
        isComplete: false,
        isGameOver: false,
        lastClearedLines: clearedLines,
        lastMoveScore: moveScore,
        lastDropRow: dropRow,
        lastDropCol: dropCol,
        isAllClear: false,
        clearingRows: completedRows.toSet(),
        clearingCols: completedCols.toSet(),
        isAnimating: true,
        canUndo: true,
      );

      _clearTimer = Timer(const Duration(milliseconds: 380), () {
        final clearedBoard = List.generate(
          newBoard.length,
          (r) => List<int>.from(newBoard[r]),
        );

        int extraGemBonus = 0;

        for (final r in completedRows) {
          for (int c = 0; c < clearedBoard.length; c++) {
            if (clearedBoard[r][c] == 9) {
              clearedBoard[r][c] = 1;
            } else {
              if (clearedBoard[r][c] == 10) extraGemBonus += 200;
              clearedBoard[r][c] = 0;
            }
          }
        }
        for (final c in completedCols) {
          for (int r = 0; r < clearedBoard.length; r++) {
            if (clearedBoard[r][c] == 9) {
              clearedBoard[r][c] = 1;
            } else {
              if (clearedBoard[r][c] == 10) extraGemBonus += 200;
              clearedBoard[r][c] = 0;
            }
          }
        }

        int remFrozen = 0;
        int remGems = 0;
        for (int r = 0; r < clearedBoard.length; r++) {
          for (int c = 0; c < clearedBoard.length; c++) {
            if (clearedBoard[r][c] == 9) remFrozen++;
            if (clearedBoard[r][c] == 10) remGems++;
          }
        }

        if (newPieces.every((p) => p == null)) {
          final freshPieces = _generateSolvable3Pieces(clearedBoard);
          final freshColors = _generate3Colors();
          for (int i = 0; i < 3; i++) {
            newPieces[i] = freshPieces[i];
            newPieceColors[i] = freshColors[i];
          }
        }

        final isAllClear = clearedBoard.every((row) => row.every((cell) => cell == 0));
        final allClearBonus = isAllClear ? 500 : 0;
        final finalScore = newScore + extraGemBonus + allClearBonus;
        final finalHighest = finalScore > intermediateHighest ? finalScore : intermediateHighest;
        if (state.isRandomMode && finalHighest > intermediateHighest) {
          progressRepository.saveEndlessHighScore(finalHighest);
        }
        bool isComplete = false;
        final level = state.level;
        if (level != null && !state.isRandomMode) {
          final targetsCleared = (remFrozen == 0 && remGems == 0);
          if (targetsCleared && finalScore >= level.targetScore) {
            isComplete = true;
          }
        }

        bool isGameOver = false;
        if (!isComplete && !BlockBlastRules.canAnyPieceBePlaced(clearedBoard, newPieces)) {
          isGameOver = true;
        }

        state = state.copyWith(
          board: clearedBoard,
          availablePieces: newPieces,
          pieceColors: newPieceColors,
          score: finalScore,
          highestScore: finalHighest,
          remainingFrozen: remFrozen,
          remainingGems: remGems,
          isComplete: isComplete,
          isGameOver: isGameOver,
          isAllClear: isAllClear,
          lastClearedLines: 0,
          clearingRows: const {},
          clearingCols: const {},
          isAnimating: false,
          canUndo: true,
        );
      });
    } else {
      if (newPieces.every((p) => p == null)) {
        final freshPieces = _generateSolvable3Pieces(newBoard);
        final freshColors = _generate3Colors();
        for (int i = 0; i < 3; i++) {
          newPieces[i] = freshPieces[i];
          newPieceColors[i] = freshColors[i];
        }
      }

      bool isComplete = false;
      final level = state.level;
      if (level != null && !state.isRandomMode) {
        if (state.remainingFrozen == 0 && state.remainingGems == 0 && newScore >= level.targetScore) {
          isComplete = true;
        }
      }

      bool isGameOver = false;
      if (!isComplete && !BlockBlastRules.canAnyPieceBePlaced(newBoard, newPieces)) {
        isGameOver = true;
      }

      state = state.copyWith(
        board: newBoard,
        availablePieces: newPieces,
        pieceColors: newPieceColors,
        score: newScore,
        highestScore: intermediateHighest,
        comboCount: currentCombo,
        totalClears: newTotalClears,
        isComplete: isComplete,
        isGameOver: isGameOver,
        lastClearedLines: clearedLines,
        lastMoveScore: moveScore,
        lastDropRow: dropRow,
        lastDropCol: dropCol,
        isAllClear: false,
        isAnimating: true,
        canUndo: true,
      );

      _animTimer = Timer(const Duration(milliseconds: 150), () {
        state = state.copyWith(isAnimating: false);
      });
    }

    return true;
  }

  void undoLastMove() {
    if (_previousStates.isEmpty) return;
    _clearTimer?.cancel();
    _animTimer?.cancel();
    final targetState = _previousStates.first;
    _previousStates.clear();
    state = targetState.copyWith(
      isAnimating: false,
      clearingRows: const {},
      clearingCols: const {},
      lastClearedLines: 0,
      lastMoveScore: 0,
      isAllClear: false,
      isGameOver: false,
      isComplete: false,
      canUndo: false,
    );
  }

  @override
  void dispose() {
    _clearTimer?.cancel();
    _animTimer?.cancel();
    super.dispose();
  }

  void resetLevel() {
    if (state.level != null) {
      _setupLevel(
        state.level!,
        isRandom: state.isRandomMode,
        difficulty: state.randomDifficulty,
        highestScore: state.highestScore,
      );
    }
  }

  Future<void> completeLevel() async {
    if (state.level != null && !state.isRandomMode) {
      await progressRepository.saveLevelCompletion(
        levelNumber: state.level!.levelNumber,
        score: state.score,
        elapsedSeconds: 0,
      );
    }
  }
}
