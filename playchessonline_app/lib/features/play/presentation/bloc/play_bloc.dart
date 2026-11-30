import 'dart:async';
import 'package:chess/chess.dart' as ch;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/widgets/interactive_chess_board.dart';
import '../../domain/entities/chess_game.dart';
import '../../domain/repositories/i_play_repository.dart';
import '../../domain/usecases/play_usecases.dart';

enum PlayMode { lobby, online, bot, local }

// --- Events ---
sealed class PlayEvent extends Equatable {
  const PlayEvent();
  @override
  List<Object?> get props => [];
}

final class PlayInitialized extends PlayEvent {
  const PlayInitialized({this.currentUserId});
  final String? currentUserId;
}

final class PlayTimeControlChanged extends PlayEvent {
  const PlayTimeControlChanged(this.timeControl);
  final String timeControl;
  @override
  List<Object?> get props => [timeControl];
}

final class PlayRatedToggled extends PlayEvent {
  const PlayRatedToggled(this.rated);
  final bool rated;
  @override
  List<Object?> get props => [rated];
}

final class PlayColorPreferenceChanged extends PlayEvent {
  const PlayColorPreferenceChanged(this.colorPreference);
  final String colorPreference;
  @override
  List<Object?> get props => [colorPreference];
}

final class PlayFindMatchRequested extends PlayEvent {
  const PlayFindMatchRequested();
}

final class PlayCancelMatchRequested extends PlayEvent {
  const PlayCancelMatchRequested();
}

final class PlayCreateChallengeRequested extends PlayEvent {
  const PlayCreateChallengeRequested();
}

final class PlayJoinChallengeRequested extends PlayEvent {
  const PlayJoinChallengeRequested(this.code);
  final String code;
  @override
  List<Object?> get props => [code];
}

final class PlayBotGameStarted extends PlayEvent {
  const PlayBotGameStarted({
    required this.bot,
    required this.playerName,
    required this.playerRating,
  });
  final BotEntity bot;
  final String playerName;
  final int playerRating;
}

final class PlayLocalGameStarted extends PlayEvent {
  const PlayLocalGameStarted();
}

final class PlayBoardMoveMade extends PlayEvent {
  const PlayBoardMoveMade(this.move);
  final ChessMoveInput move;
}

final class PlayBoardFlipped extends PlayEvent {
  const PlayBoardFlipped();
}

final class PlayDrawOffered extends PlayEvent {
  const PlayDrawOffered();
}

final class PlayDrawResponded extends PlayEvent {
  const PlayDrawResponded(this.accept);
  final bool accept;
}

final class PlayDrawClaimed extends PlayEvent {
  const PlayDrawClaimed();
}

final class PlayResigned extends PlayEvent {
  const PlayResigned();
}

final class PlayRematchAction extends PlayEvent {
  const PlayRematchAction();
}

final class PlayChatSent extends PlayEvent {
  const PlayChatSent(this.message);
  final String message;
}

final class PlayReturnedToLobby extends PlayEvent {
  const PlayReturnedToLobby();
}

final class _PlaySocketReceived extends PlayEvent {
  const _PlaySocketReceived(this.socketEvent);
  final PlaySocketEvent socketEvent;
}

// --- State ---
class PlayState extends Equatable {
  const PlayState({
    this.mode = PlayMode.lobby,
    this.selectedTimeControl = '10+0',
    this.rated = true,
    this.colorPreference = 'random',
    this.bots = const [],
    this.activeBot,
    this.inQueue = false,
    this.challengeCode,
    this.onlineGameId,
    this.playerColor,
    this.flipped = false,
    this.fen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
    this.pgn = '',
    this.isWhiteTurn = true,
    this.lastFrom,
    this.lastTo,
    this.premove,
    this.moveHistory = const [],
    this.gameOver = false,
    this.resultText = '',
    this.openingLabel,
    this.opponentDisconnected = false,
    this.rematchOffered = false,
    this.pendingIncomingDrawOffer = false,
    this.whiteTimeMs = 600000,
    this.blackTimeMs = 600000,
    this.whiteName = 'White',
    this.blackName = 'Black',
    this.whiteRating = 1200,
    this.blackRating = 1200,
    this.chat = const [],
    this.toastMessage,
  });

  final PlayMode mode;
  final String selectedTimeControl;
  final bool rated;
  final String colorPreference;
  final List<BotEntity> bots;
  final BotEntity? activeBot;
  final bool inQueue;
  final String? challengeCode;
  final String? onlineGameId;
  final ch.Color? playerColor;
  final bool flipped;
  final String fen;
  final String pgn;
  final bool isWhiteTurn;
  final String? lastFrom;
  final String? lastTo;
  final ChessMoveInput? premove;
  final List<String> moveHistory;
  final bool gameOver;
  final String resultText;
  final String? openingLabel;
  final bool opponentDisconnected;
  final bool rematchOffered;
  final bool pendingIncomingDrawOffer;
  final int whiteTimeMs;
  final int blackTimeMs;
  final String whiteName;
  final String blackName;
  final int whiteRating;
  final int blackRating;
  final List<Map<String, String>> chat;
  final String? toastMessage;

  PlayState copyWith({
    PlayMode? mode,
    String? selectedTimeControl,
    bool? rated,
    String? colorPreference,
    List<BotEntity>? bots,
    BotEntity? activeBot,
    bool clearActiveBot = false,
    bool? inQueue,
    String? challengeCode,
    bool clearChallengeCode = false,
    String? onlineGameId,
    ch.Color? playerColor,
    bool clearPlayerColor = false,
    bool? flipped,
    String? fen,
    String? pgn,
    bool? isWhiteTurn,
    String? lastFrom,
    bool clearLastFrom = false,
    String? lastTo,
    bool clearLastTo = false,
    ChessMoveInput? premove,
    bool clearPremove = false,
    List<String>? moveHistory,
    bool? gameOver,
    String? resultText,
    String? openingLabel,
    bool clearOpeningLabel = false,
    bool? opponentDisconnected,
    bool? rematchOffered,
    bool? pendingIncomingDrawOffer,
    int? whiteTimeMs,
    int? blackTimeMs,
    String? whiteName,
    String? blackName,
    int? whiteRating,
    int? blackRating,
    List<Map<String, String>>? chat,
    String? toastMessage,
    bool clearToast = false,
  }) {
    return PlayState(
      mode: mode ?? this.mode,
      selectedTimeControl: selectedTimeControl ?? this.selectedTimeControl,
      rated: rated ?? this.rated,
      colorPreference: colorPreference ?? this.colorPreference,
      bots: bots ?? this.bots,
      activeBot: clearActiveBot ? null : (activeBot ?? this.activeBot),
      inQueue: inQueue ?? this.inQueue,
      challengeCode: clearChallengeCode ? null : (challengeCode ?? this.challengeCode),
      onlineGameId: onlineGameId ?? this.onlineGameId,
      playerColor: clearPlayerColor ? null : (playerColor ?? this.playerColor),
      flipped: flipped ?? this.flipped,
      fen: fen ?? this.fen,
      pgn: pgn ?? this.pgn,
      isWhiteTurn: isWhiteTurn ?? this.isWhiteTurn,
      lastFrom: clearLastFrom ? null : (lastFrom ?? this.lastFrom),
      lastTo: clearLastTo ? null : (lastTo ?? this.lastTo),
      premove: clearPremove ? null : (premove ?? this.premove),
      moveHistory: moveHistory ?? this.moveHistory,
      gameOver: gameOver ?? this.gameOver,
      resultText: resultText ?? this.resultText,
      openingLabel: clearOpeningLabel ? null : (openingLabel ?? this.openingLabel),
      opponentDisconnected: opponentDisconnected ?? this.opponentDisconnected,
      rematchOffered: rematchOffered ?? this.rematchOffered,
      pendingIncomingDrawOffer: pendingIncomingDrawOffer ?? this.pendingIncomingDrawOffer,
      whiteTimeMs: whiteTimeMs ?? this.whiteTimeMs,
      blackTimeMs: blackTimeMs ?? this.blackTimeMs,
      whiteName: whiteName ?? this.whiteName,
      blackName: blackName ?? this.blackName,
      whiteRating: whiteRating ?? this.whiteRating,
      blackRating: blackRating ?? this.blackRating,
      chat: chat ?? this.chat,
      toastMessage: clearToast ? null : (toastMessage ?? this.toastMessage),
    );
  }

  @override
  List<Object?> get props => [
        mode,
        selectedTimeControl,
        rated,
        colorPreference,
        bots,
        activeBot,
        inQueue,
        challengeCode,
        onlineGameId,
        playerColor,
        flipped,
        fen,
        isWhiteTurn,
        lastFrom,
        lastTo,
        premove,
        moveHistory,
        gameOver,
        resultText,
        openingLabel,
        opponentDisconnected,
        rematchOffered,
        pendingIncomingDrawOffer,
        whiteTimeMs,
        blackTimeMs,
        chat,
        toastMessage,
      ];
}

// --- BLoC ---
class PlayBloc extends Bloc<PlayEvent, PlayState> {
  PlayBloc({required IPlayRepository repository})
      : _repository = repository,
        _getBots = GetBotsUseCase(repository),
        _requestBotMove = RequestBotMoveUseCase(repository),
        _saveGame = SaveGameUseCase(repository),
        super(const PlayState()) {
    on<PlayInitialized>(_onInit);
    on<PlayTimeControlChanged>((e, emit) => emit(state.copyWith(selectedTimeControl: e.timeControl)));
    on<PlayRatedToggled>((e, emit) => emit(state.copyWith(rated: e.rated)));
    on<PlayColorPreferenceChanged>((e, emit) => emit(state.copyWith(colorPreference: e.colorPreference)));
    on<PlayFindMatchRequested>(_onFindMatch);
    on<PlayCancelMatchRequested>((_, __) => _repository.cancelMatch());
    on<PlayCreateChallengeRequested>(_onCreateChallenge);
    on<PlayJoinChallengeRequested>((e, _) => _repository.joinChallenge(e.code));
    on<PlayBotGameStarted>(_onStartBotGame);
    on<PlayLocalGameStarted>(_onStartLocalGame);
    on<PlayBoardMoveMade>(_onBoardMove);
    on<PlayBoardFlipped>((_, emit) => emit(state.copyWith(flipped: !state.flipped)));
    on<PlayDrawOffered>((_, __) {
      if (state.onlineGameId != null) _repository.offerDraw(state.onlineGameId!);
    });
    on<PlayDrawResponded>((e, emit) {
      if (state.onlineGameId != null) _repository.respondDraw(state.onlineGameId!, e.accept);
      emit(state.copyWith(pendingIncomingDrawOffer: false));
    });
    on<PlayDrawClaimed>((_, __) {
      if (state.onlineGameId != null) _repository.claimDraw(state.onlineGameId!);
    });
    on<PlayResigned>((_, __) {
      if (state.onlineGameId != null) _repository.resign(state.onlineGameId!);
    });
    on<PlayRematchAction>((_, __) {
      if (state.onlineGameId == null) return;
      if (state.rematchOffered) {
        _repository.acceptRematch(state.onlineGameId!);
      } else {
        _repository.requestRematch(state.onlineGameId!);
      }
    });
    on<PlayChatSent>((e, _) {
      if (state.onlineGameId != null && e.message.trim().isNotEmpty) {
        _repository.sendChat(state.onlineGameId!, e.message.trim());
      }
    });
    on<PlayReturnedToLobby>((_, emit) => emit(state.copyWith(mode: PlayMode.lobby, clearToast: true)));
    on<_PlaySocketReceived>(_onSocketEvent);
  }

  final IPlayRepository _repository;
  final GetBotsUseCase _getBots;
  final RequestBotMoveUseCase _requestBotMove;
  final SaveGameUseCase _saveGame;

  StreamSubscription<PlaySocketEvent>? _sub;
  ch.Chess _localChess = ch.Chess();
  String? _currentUserId;

  Future<void> _onInit(PlayInitialized event, Emitter<PlayState> emit) async {
    _currentUserId = event.currentUserId;
    _sub ??= _repository.watchSocketEvents().listen((e) => add(_PlaySocketReceived(e)));
    final botsRes = await _getBots();
    if (botsRes case Success<List<BotEntity>>(value: final bots)) {
      emit(state.copyWith(bots: bots));
    }
  }

  void _onFindMatch(PlayFindMatchRequested event, Emitter<PlayState> emit) {
    _repository.findMatch(
      timeControl: state.selectedTimeControl,
      rated: state.rated,
      colorPreference: state.colorPreference,
    );
  }

  void _onCreateChallenge(PlayCreateChallengeRequested event, Emitter<PlayState> emit) {
    _repository.createChallenge(
      timeControl: state.selectedTimeControl,
      rated: state.rated,
      colorPreference: state.colorPreference,
    );
  }

  void _onStartBotGame(PlayBotGameStarted event, Emitter<PlayState> emit) {
    _localChess = ch.Chess();
    emit(state.copyWith(
      mode: PlayMode.bot,
      activeBot: event.bot,
      fen: _localChess.fen,
      pgn: '',
      isWhiteTurn: true,
      playerColor: ch.Color.WHITE,
      flipped: false,
      moveHistory: const [],
      clearLastFrom: true,
      clearLastTo: true,
      clearPremove: true,
      gameOver: false,
      resultText: '',
      clearOpeningLabel: true,
      whiteName: event.playerName,
      whiteRating: event.playerRating,
      blackName: '${event.bot.name} (Bot)',
      blackRating: event.bot.rating,
      whiteTimeMs: 600000,
      blackTimeMs: 600000,
      clearToast: true,
    ));
  }

  void _onStartLocalGame(PlayLocalGameStarted event, Emitter<PlayState> emit) {
    _localChess = ch.Chess();
    emit(state.copyWith(
      mode: PlayMode.local,
      clearActiveBot: true,
      fen: _localChess.fen,
      pgn: '',
      isWhiteTurn: true,
      clearPlayerColor: true,
      flipped: false,
      moveHistory: const [],
      clearLastFrom: true,
      clearLastTo: true,
      clearPremove: true,
      gameOver: false,
      resultText: '',
      clearOpeningLabel: true,
      whiteName: 'White',
      whiteRating: 1200,
      blackName: 'Black',
      blackRating: 1200,
      whiteTimeMs: 600000,
      blackTimeMs: 600000,
      clearToast: true,
    ));
  }

  Future<void> _onBoardMove(PlayBoardMoveMade event, Emitter<PlayState> emit) async {
    if (state.gameOver) return;
    final input = event.move;

    if (state.mode == PlayMode.online) {
      final isMyTurn = state.playerColor == null ||
          (state.isWhiteTurn && state.playerColor == ch.Color.WHITE) ||
          (!state.isWhiteTurn && state.playerColor == ch.Color.BLACK);
      if (!isMyTurn) {
        emit(state.copyWith(premove: input));
        return;
      }
      if (state.onlineGameId != null) {
        _repository.makeMove(
          gameId: state.onlineGameId!,
          from: input.from,
          to: input.to,
          promotion: input.promotion ?? 'q',
          expectedVersion: state.moveHistory.length,
        );
      }
      return;
    }

    final moved = _localChess.move({
      'from': input.from,
      'to': input.to,
      if (input.promotion != null) 'promotion': input.promotion,
    });
    if (!moved) return;

    final history = _localChess.san_moves().whereType<String>().toList();
    emit(state.copyWith(
      fen: _localChess.fen,
      pgn: _localChess.pgn(),
      isWhiteTurn: _localChess.turn == ch.Color.WHITE,
      lastFrom: input.from,
      lastTo: input.to,
      moveHistory: history,
    ));

    if (_checkLocalGameOver(emit, history)) return;

    if (state.mode == PlayMode.bot && state.activeBot != null && _localChess.turn == ch.Color.BLACK) {
      final botRes = await _requestBotMove(fen: _localChess.fen, botId: state.activeBot!.id);
      switch (botRes) {
        case Success<BotMoveResponse?>(value: final botMove) when botMove != null:
          _localChess.move({
            'from': botMove.from,
            'to': botMove.to,
            if (botMove.promotion != null) 'promotion': botMove.promotion,
          });
          final updatedHistory = _localChess.san_moves().whereType<String>().toList();
          emit(state.copyWith(
            fen: _localChess.fen,
            pgn: _localChess.pgn(),
            isWhiteTurn: _localChess.turn == ch.Color.WHITE,
            lastFrom: botMove.from,
            lastTo: botMove.to,
            moveHistory: updatedHistory,
          ));
          _checkLocalGameOver(emit, updatedHistory);
        case Err<BotMoveResponse?>(failure: final f):
          emit(state.copyWith(toastMessage: f.message));
        default:
          break;
      }
    }
  }

  bool _checkLocalGameOver(Emitter<PlayState> emit, List<String> history) {
    if (!_localChess.game_over) return false;
    var result = '1/2-1/2';
    var term = 'draw';
    String? winner;
    if (_localChess.in_checkmate) {
      winner = _localChess.turn == ch.Color.WHITE ? 'black' : 'white';
      result = winner == 'white' ? '1-0' : '0-1';
      term = 'checkmate';
    } else if (_localChess.in_stalemate) {
      term = 'stalemate';
    }
    emit(state.copyWith(gameOver: true, resultText: '$result ($term)'));
    _saveGame({
      'whiteUsername': state.whiteName,
      'blackUsername': state.blackName,
      'whiteRating': state.whiteRating,
      'blackRating': state.blackRating,
      'isBotGame': state.mode == PlayMode.bot,
      'result': result,
      'termination': term,
      'winner': winner,
      'pgn': _localChess.pgn(),
      'fen': _localChess.fen,
      'moves': history,
    });
    return true;
  }

  void _onSocketEvent(_PlaySocketReceived wrapper, Emitter<PlayState> emit) {
    switch (wrapper.socketEvent) {
      case QueueJoinedSocketEvent():
        emit(state.copyWith(inQueue: true));
      case QueueCancelledSocketEvent():
        emit(state.copyWith(inQueue: false));
      case ChallengeCreatedSocketEvent(code: final code):
        emit(state.copyWith(challengeCode: code));
      case MatchFoundSocketEvent e:
        final color = e.yourColor == 'white' ? ch.Color.WHITE : ch.Color.BLACK;
        _localChess = ch.Chess();
        emit(state.copyWith(
          mode: PlayMode.online,
          inQueue: false,
          clearChallengeCode: true,
          onlineGameId: e.gameId,
          playerColor: color,
          flipped: color == ch.Color.BLACK,
          fen: _localChess.fen,
          pgn: '',
          isWhiteTurn: true,
          moveHistory: const [],
          clearLastFrom: true,
          clearLastTo: true,
          clearPremove: true,
          gameOver: false,
          resultText: '',
          clearOpeningLabel: true,
          opponentDisconnected: false,
          rematchOffered: false,
          pendingIncomingDrawOffer: false,
          chat: const [],
          whiteName: e.whiteName,
          whiteRating: e.whiteRating,
          whiteTimeMs: e.whiteTimeMs,
          blackName: e.blackName,
          blackRating: e.blackRating,
          blackTimeMs: e.blackTimeMs,
          clearToast: true,
        ));
      case MoveMadeSocketEvent e:
        if (e.gameId != state.onlineGameId) return;
        _localChess = ch.Chess.fromFEN(e.fen);
        final isW = _localChess.turn == ch.Color.WHITE;
        final updated = [...state.moveHistory, e.san];
        final pendingPremove = state.premove;
        final isMyTurn = state.playerColor != null &&
            ((isW && state.playerColor == ch.Color.WHITE) || (!isW && state.playerColor == ch.Color.BLACK));

        emit(state.copyWith(
          opponentDisconnected: false,
          fen: e.fen,
          pgn: _localChess.pgn(),
          isWhiteTurn: isW,
          lastFrom: e.from,
          lastTo: e.to,
          moveHistory: updated,
          whiteTimeMs: e.whiteTimeMs ?? state.whiteTimeMs,
          blackTimeMs: e.blackTimeMs ?? state.blackTimeMs,
          clearPremove: pendingPremove != null && isMyTurn,
        ));

        if (pendingPremove != null && isMyTurn && !state.gameOver) {
          add(PlayBoardMoveMade(pendingPremove));
        }
      case MoveRejectedSocketEvent(error: final error):
        emit(state.copyWith(toastMessage: error));
      case ClockSyncSocketEvent e:
        if (e.gameId != state.onlineGameId) return;
        emit(state.copyWith(
          whiteTimeMs: e.whiteTimeMs ?? state.whiteTimeMs,
          blackTimeMs: e.blackTimeMs ?? state.blackTimeMs,
        ));
      case OpponentDisconnectedSocketEvent(gameId: final gId):
        if (gId != state.onlineGameId) return;
        emit(state.copyWith(opponentDisconnected: true));
      case DrawOfferedSocketEvent e:
        if (e.gameId != state.onlineGameId) return;
        final myColorStr = state.playerColor == ch.Color.WHITE ? 'white' : 'black';
        if (e.byColor != myColorStr) {
          emit(state.copyWith(pendingIncomingDrawOffer: true));
        }
      case RematchOfferedSocketEvent e:
        if (e.gameId != state.onlineGameId) return;
        if (e.byUserId != _currentUserId) {
          emit(state.copyWith(rematchOffered: true));
        }
      case ChatMessageSocketEvent e:
        if (e.gameId != state.onlineGameId) return;
        emit(state.copyWith(chat: [...state.chat, {'sender': e.sender, 'message': e.message}]));
      case GameOverSocketEvent e:
        if (e.gameId != state.onlineGameId) return;
        emit(state.copyWith(
          gameOver: true,
          opponentDisconnected: false,
          resultText: '${e.result} (${e.termination})',
          openingLabel: e.openingLabel,
        ));
    }
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}

