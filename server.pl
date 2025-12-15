:- use_module(library(http/thread_httpd)).
:- use_module(library(http/http_dispatch)).
:- use_module(library(http/http_files)).
:- use_module(library(http/http_json)).
:- use_module(library(http/json)).
:- use_module(library(http/http_cors)).

% === utils ==

list_sum([], Sum, Sum).
list_sum([X|L], Acc, Sum) :- Acc_new is Acc + X, list_sum(L, Acc_new, Sum).

% === hex ===

hexagon_side(40).
:- hexagon_side(Side), Width is 2 * Side, assertz(hexagon_width(Width)).
:- hexagon_side(Side), Height is 2.25 * Side, assertz(hexagon_height(Height)).

%ii**
grid_to_pos(X, Y, X_html, Y_html) :- 
    hexagon_width(Width),
    hexagon_height(Height),
    X_html is (X + Y / 2) * Width + 300,
    Y_html is Y * Height * 3 / 4 + 250.

%ii**
adjacent_unsafe(X1, Y, X2, Y) :- X2 is X1 - 1.
adjacent_unsafe(X1, Y, X2, Y) :- X2 is X1 + 1.
adjacent_unsafe(X, Y1, X, Y2) :- Y2 is Y1 + 1.
adjacent_unsafe(X, Y1, X, Y2) :- Y2 is Y1 - 1.
adjacent_unsafe(X1, Y1, X2, Y2) :- X2 is X1 + 1, Y2 is Y1 - 1.
adjacent_unsafe(X1, Y1, X2, Y2) :- X2 is X1 - 1, Y2 is Y1 + 1.

%i
init_board(R) :- 
    retractall(hex_depth(_, _, _)),
    retractall(hex(_, _)),
    retractall(hex_html(_, _, _, _)),
    init_board(0, 0, R).
init_board(_) :- retractall(hex_depth(_, _, _)).

%iii
init_board(X, Y, R) :-
    retractall(hex_depth(X, Y, _)),
    assertz(hex_depth(X, Y, R)),
    (   hex(X, Y)
        -> true
    ;   assertz(hex(X, Y)),
        grid_to_pos(X, Y, X_html, Y_html),
        assertz(hex_html(X, Y, X_html, Y_html))),
    fail.
init_board(X, Y, R) :-
    R_next is R - 1,
    R_next > 0,
    adjacent_unsafe(X, Y, X_adj, Y_adj),
    \+ (hex_depth(X_adj, Y_adj, R_prev),
    R_prev >= R),
    init_board(X_adj, Y_adj, R_next).

%o
board_positions(Positions) :- 
    hexagon_width(Width), 
    hexagon_height(Height),
    findall(
        pos{
            x_grid: X,
            y_grid: Y,
            x: X_html,
            y: Y_html,
            width: Width,
            height: Height
        },
        hex_html(X, Y, X_html, Y_html),
        Positions
    ).

%ii**
adjacent(X1, Y1, X2, Y2) :-
    adjacent_unsafe(X1, Y1, X2, Y2),
    hex(X2, Y2).

% %iiiii**
over(X1, Y1, X2, Y2, X3, Y3) :-
    X_delta is X2 - X1,
    Y_delta is Y2 - Y1,
    X3 is X2 + X_delta,
    Y3 is Y2 + Y_delta,
    hex(X3, Y3).

% == color ==

color(white).
color(black).

%i
update_color(Color) :-
    color(Color_other),
    dif(Color, Color_other),
    retractall(turn(Color)),
    assertz(turn(Color_other)).

% === piece ===

:- dynamic piece/5. % piece(State_id, X_grid, Y_grid, Color, Type)

%ii
init_piceces(R, N_rows) :-
    N is R - N_rows,
    init_piceces(R, N, N).

%iii
init_piceces(R, C, N) :- 
    C < R,
    C_next is C + 1,
    init_piceces(R, C_next, N),
    Black_shift is 1 - R,
    White_shift is C - R + 1,
    C_neg is -C,
    Length is R + R - C - 1,
    make_horizontal_line(Black_shift, C, Length, black),
    make_horizontal_line(White_shift, C_neg, Length, white).
init_piceces(_, _, _).

%iiii
make_horizontal_line(X, Y, _, Color) :-
    assertz(piece(0, X, Y, Color, base)),
    fail.
make_horizontal_line(X, Y, Length, Color) :-
    X_next is X + 1,
    Length_next is Length - 1,
    Length_next > 0,
    make_horizontal_line(X_next, Y, Length_next, Color).
make_horizontal_line(_, _, _, _).

%iiii*****
next_piece(State_id, X1, Y1, X2, Y2, Color, X1, Y1, X2, Y2) :-
    piece(State_id, X2, Y2, Color, _), !.

next_piece(State_id, X1, Y1, X2, Y2, Color, X_prev, Y_prev, X3, Y3) :-
    over(X1, Y1, X2, Y2, X_over, Y_over),
    next_piece(State_id, X2, Y2, X_over, Y_over, Color, X_prev, Y_prev, X3, Y3).

%iiii**
next_free(State_id, X1, Y1, X2, Y2, X3, Y3) :-
    \+ piece(State_id, X2, Y2, _, _),
    (
        X3 = X2,
        Y3 = Y2;
        over(X1, Y1, X2, Y2, X_over, Y_over),
        next_free(State_id, X2, Y2, X_over, Y_over, X3, Y3)
    ).

%iii**
half_adjacent_unsafe(X1, Y1, white, X2, Y2) :-
    X2 is X1 - 1,
    Y2 is Y1 + 1.
    
half_adjacent_unsafe(X1, Y1, white, X2, Y2) :-
    X2 is X1,
    Y2 is Y1 + 1.

half_adjacent_unsafe(X1, Y1, black, X2, Y2) :-
    X2 is X1 + 1,
    Y2 is Y1 - 1.
    
half_adjacent_unsafe(X1, Y1, black, X2, Y2) :-
    X2 is X1,
    Y2 is Y1 - 1.

%iii*
update_piece_type(_, _, queen, queen) :- !.
update_piece_type(white, R_max, _, queen) :- 
    radius(R),
    R_max is R-1, !.
update_piece_type(black, R_neg, _, queen) :-
    radius(R),
    R_neg is 1-R, !.
update_piece_type(_, _, _, base).

% == game state ==

:- dynamic turn/2. % turn(State_id, Сolor)
:- dynamic max_state_id/1. % max_state_id(State_id)
:- dynamic current_state_id/1. % current_state_id(State_id)

%*
update_max_state_id(State_id_new) :-
    max_state_id(Max_state_id),
    State_id_new is Max_state_id + 1,
    retractall(max_state_id(Max_state_id)),
    assertz(max_state_id(State_id_new)).

%i
update_current_state_id(State_id_new) :-
    retractall(current_state_id(_)),
    assertz(current_state_id(State_id_new)).

%io
game_state(State_id, State) :-
    findall(
        piece{
            x: X,
            y: Y,
            color: Color,
            type: Type
        },
        piece(State_id, X, Y, Color, Type),
        Pieces
    ),
    State = state{
        pieces: Pieces
    }.

%ii
copy_game_state(State_id_src, State_id_dst) :-
    findall(
        piece{
            x: X,
            y: Y,
            color: Color,
            type: Type
        },
        piece(State_id_src, X, Y, Color, Type),
        Pieces
    ),
    member(Piece, Pieces),
    assertz(piece(
        State_id_dst,
        Piece.x,
        Piece.y,
        Piece.color,
        Piece.type
    )),
    fail.
copy_game_state(_, _).

%iiiiiii**
attack_move(State_id, X, Y, X_adj, Y_adj, Color_other, base, X_move, Y_move) :-
    piece(State_id, X_adj, Y_adj, Color_other, _),
    over(X, Y, X_adj, Y_adj, X_next, Y_next),
    \+ piece(State_id, X_next, Y_next, _, _),
    X_next = X_move, Y_next = Y_move.

attack_move(State_id, X, Y, X_adj, Y_adj, Color_other, queen, X_move, Y_move) :-
    next_piece(State_id, X, Y, X_adj, Y_adj, Color_other, X_prev, Y_prev, X_piece, Y_piece),
    over(X_prev, Y_prev, X_piece, Y_piece, X_next, Y_next),
    next_free(State_id, X_piece, Y_piece, X_next, Y_next, X_move, Y_move).

%iiiiiii**
non_attack_move(State_id, X, Y, X_adj, Y_adj, Color, base, X_adj, Y_adj) :-
    half_adjacent_unsafe(X, Y, Color, X_adj, Y_adj),
    \+ piece(State_id, X_adj, Y_adj, _, _).

non_attack_move(State_id, X, Y, X_adj, Y_adj, _, queen, X_move, Y_move) :-
    next_free(State_id, X, Y, X_adj, Y_adj, X_move, Y_move).

%iiiiio
find_attack_moves(State_id, X, Y, Type, Color_other, Moves) :-
    findall(
        adj(X_adj, Y_adj),
        adjacent(X, Y, X_adj, Y_adj),
        Adjacents
    ),
    findall(
        pos{
            x: X_move,
            y: Y_move
        },
        (
            member(adj(X_adj, Y_adj), Adjacents),
            attack_move(State_id, X, Y, X_adj, Y_adj, Color_other, Type, X_move, Y_move)
        ),
        Moves
    ).

%iiiiio
find_normal_moves(State_id, X, Y, Type, Color, Moves) :-
    findall(
        adj(X_adj, Y_adj),
        adjacent(X, Y, X_adj, Y_adj),
        Adjacents
    ),
    findall(
        pos{
            x: X_move,
            y: Y_move
        },
        (
            member(adj(X_adj, Y_adj), Adjacents),
            non_attack_move(State_id, X, Y, X_adj, Y_adj, Color, Type, X_move, Y_move)
        ),
        Moves
    ).

:- dynamic possible_moves_cached/2. % possible_moves_cached(State_id, All_moves)
:- dynamic move_cached/6. % move_cached(State_id, X, Y, X_move, Y_move, State_id_new)

%io
compute_all_possible_moves(State_id, All_moves) :-
    turn(State_id, Color),
    color(Color_other),
    dif(Color, Color_other),
    findall(
        pos{
            x: X,
            y: Y,
            type: Type
        }, 
            piece(State_id, X, Y, Color, Type), 
            Pieces
    ),
    findall(
        piece_moves{
            piece: pos{
                x: X,
                y: Y
            }, 
            moves: Moves, 
            type: attack
        },
        (
            member(
                pos{
                    x: X,
                    y: Y,
                    type: Type
                },
                Pieces
            ),
            find_attack_moves(State_id, X, Y, Type, Color_other, Moves),
            Moves = [_|_]
        ),
        Attack_moves_list 
    ),
    (   Attack_moves_list  = [_|_] 
    ->  All_moves = Attack_moves_list 
    ;   findall(
            piece_moves{
                piece: pos{
                    x: X,
                    y: Y
                }, 
                moves: Moves, 
                type: move
            },
            (
                member(
                    pos{
                        x: X,
                        y: Y,
                        type: Type
                    },
                    Pieces
                ),
                find_normal_moves(State_id, X, Y, Type, Color, Moves)
            ),
            All_moves
        )
    ).

%io
get_all_possible_moves(State_id, All_moves) :-
    (
        possible_moves_cached(State_id, All_moves), !
        ;   compute_all_possible_moves(State_id, All_moves),
            assertz(possible_moves_cached(State_id, All_moves))
    ).

%iiio*
get_possible_moves(State_id, X, Y, Moves, MoveType) :-
    get_all_possible_moves(State_id, All_moves),
    (   member(
            piece_moves{
                piece: pos{
                    x: X,
                    y: Y
                }, 
                moves: Moves, 
                type: MoveType
            },
            All_moves
        ), !
    ;   Moves = [], 
        MoveType = none
    ).

%iiiiiii**
find_captured_piece(State_id, X, Y, X_move, Y_move, base, Color_other, X_cap, Y_cap) :-
    adjacent(X, Y, X_cap, Y_cap),
    piece(State_id, X_cap, Y_cap, Color_other, _),
    over(X, Y, X_cap, Y_cap, X_move, Y_move).

find_captured_piece(State_id, X, Y, X_move, Y_move, queen, Color_other, X_cap, Y_cap) :-
    adjacent(X, Y, X_adj, Y_adj),
    next_piece(State_id, X, Y, X_adj, Y_adj, Color_other, X_prev, Y_prev, X_cap, Y_cap),
    over(X_prev, Y_prev, X_cap, Y_cap, X_over, Y_over),
    (   X_over = X_move, Y_over = Y_move
    ;   next_free(State_id, X_cap, Y_cap, X_over, Y_over, X_move, Y_move)).

%iiiii
compute_move(State_id, X, Y, X_move, Y_move, State_id_new) :-
    get_all_possible_moves(State_id, All_moves),
    member(
        piece_moves{
            piece: pos{
                x: X,
                y: Y
            },
            moves: Moves,
            type: MoveType
        },
        All_moves
    ),
    member(
        pos{
            x: X_move,
            y: Y_move
        },
        Moves
    ),
    piece(State_id, X, Y, Color, Type),
    color(Color_other),
    dif(Color, Color_other),
    update_max_state_id(State_id_new),
    copy_game_state(State_id, State_id_new),
    retractall(piece(State_id_new, X, Y, _, _)),
    update_piece_type(Color, Y_move, Type, Type_new),
    assert(piece(State_id_new, X_move, Y_move, Color, Type_new)),
    (   MoveType = attack
    ->  find_captured_piece(State_id, X, Y, X_move, Y_move, Type, Color_other, X_cap, Y_cap),
        retractall(piece(State_id_new, X_cap, Y_cap, Color_other, _)),
        (   find_attack_moves(State_id_new, X_move, Y_move, Type_new, Color_other, Attack_moves_new),
            Attack_moves_new = [_|_]
        ->  assert(turn(State_id_new, Color))
        ;   assert(turn(State_id_new, Color_other))
        )
    ;   assert(turn(State_id_new, Color_other))
    ).

%iiiii*
make_move(State_id, X, Y, X_move, Y_move, State_id_new) :-
    (
        move_cached(State_id, X, Y, X_move, Y_move, State_id_new), !
        ;   compute_move(State_id, X, Y, X_move, Y_move, State_id_new),
            assertz(move_cached(State_id, X, Y, X_move, Y_move, State_id_new))
    ).

% == bot opponent ==

%iiii*
score_piece(R, Y, white, base, PieceScore) :-
    !, PieceScore is 3 * R + Y.

score_piece(R, Y, black, base, PieceScore) :-
    !, PieceScore is Y - 3 * R.

score_piece(R, _, white, queen, PieceScore) :-
    !, PieceScore is 7 * R.

score_piece(R, _, black, queen, PieceScore) :-
    !, PieceScore is - 7 * R.

%i*
state_score(State_id, Score) :-
    \+ piece(State_id, _, _, white, _), !,
    Score is -inf.

state_score(State_id, Score) :-
    \+ piece(State_id, _, _, black, _), !,
    Score is inf.

state_score(State_id, Score) :-
    radius(R),
    findall(
        PieceScore,
        (   piece(State_id, _, Y, Color, Type),
            score_piece(R, Y, Color, Type, PieceScore)
        ),
        PieceScores
    ),
    list_sum(PieceScores, 0, Score).

%i*
max_score([], []).
max_score([X|XS], Move) :- max_score(XS, X, Move).

%ii*
max_score([], X, X).

max_score([X|XS], Acc, Move) :-
    X = choice{
        state_id: _,
        score: Score
    },
    Acc = choice{
        state_id: _,
        score: Score_acc
    },
    (   Score >= Score_acc
    ->  max_score(XS, X, Move)
    ;   max_score(XS, Acc, Move)
    ).

%i*
min_score([], []).
min_score([X|XS], Move) :- min_score(XS, X, Move).

%ii*
min_score([], X, X).

min_score([X|XS], Acc, Move) :-
    X = choice{
        state_id: _,
        score: Score
    },
    Acc = choice{
        state_id: _,
        score: Score_acc
    },
    (   Score =< Score_acc
    ->  min_score(XS, X, Move)
    ;   min_score(XS, Acc, Move)
    ).

%iii*
bot_choose_move(State_id, Depth, Color, State_id_new) :-
    bot_choose_move(State_id, Depth, Color, _, State_id_new).

%iii**
bot_choose_move(State_id, Depth, _, Score, State_id) :-
    state_score(State_id, Score),
    (   Depth = 0, !
    ;   Score = inf, !
    ;   Score = -inf, !).

bot_choose_move(State_id, Depth, Color, Score, State_id_new) :-
    Depth > 0,
    Depth_next is Depth - 1,
    get_all_possible_moves(State_id, All_moves),
    findall(
        choice{
            state_id: State_id_choice,
            score: Score_choice
        },
        (
            member(
                piece_moves{
                    piece: pos{
                        x: X_choice,
                        y: Y_choice
                    }, 
                    moves: Moves,
                    type: _
                },
                All_moves
            ),
            member(
                pos{
                    x: X_move_choice,
                    y: Y_move_choice
                },
                Moves
            ),
            make_move(State_id, X_choice, Y_choice, X_move_choice, Y_move_choice, State_id_choice),
            turn(State_id_choice, Color_new),
            (   Color = Color_new
            ->  Depth_new = Depth
            ;   Depth_new = Depth_next),
            bot_choose_move(State_id_choice, Depth_new, Color_new, Score_choice, _)
        ),
        Choices
    ),
    Choices = [_|_], !,
    (   Color = white
    ->  max_score(Choices, Choice)
    ;   min_score(Choices, Choice)),
    Choice = choice{
        state_id: State_id_new,
        score: Score
    }.

bot_choose_move(State_id, _, white, -inf, State_id).
bot_choose_move(State_id, _, black, +inf, State_id).

%o
bot_move(State_id_new) :-
    current_state_id(State_id),
    turn(State_id, Color),
    bot_depth(Depth),
    bot_choose_move(State_id, Depth, Color, State_id_new),
    cut_branches(State_id, State_id_new),
    update_current_state_id(State_id_new).

cut_branches(State_id, State_id_new) :-
    retractall(possible_moves_cached(State_id, _)),
    move_cached(State_id, X, Y, X_move, Y_move, State_id_next),
    dif(State_id_new, State_id_next),
    cut_branches(State_id_next, 'all'),
    retractall(move_cached(State_id, X, Y, X_move, Y_move, State_id_next)),
    fail.
cut_branches(_, _).

% == init game ==

radius(4).
piece_rows(2).
bot_depth(4).

initialize_game :-
    radius(R),
    piece_rows(Rows),
    init_board(R),
    retractall(piece(_, _, _, _, _)),
    init_piceces(R, Rows),
    retractall(current_state_id(_)),
    assertz(current_state_id(0)),
    retractall(max_state_id(_)),
    assertz(max_state_id(0)),
    retractall(turn(_, _)),
    assertz(turn(0, white)),
    retractall(possible_moves_cached(_, _)),
    retractall(move_cached(_, _, _, _, _, _)).

% == http ==

:- http_handler(root(.), http_reply_from_files('public', []), [prefix]).
:- http_handler('/api/state', get_game_state, []).
:- http_handler('/api/board', get_board, []).
:- http_handler('/api/config', get_config, []).
:- http_handler('/api/reset', reset_game, [method(post)]).
:- http_handler('/api/possible_moves', get_possible_moves_handler, [method(get)]).
:- http_handler('/api/move', move_piece_handler, [method(post)]).
:- http_handler('/api/bot_move', bot_move_handler, [method(post)]).

get_game_state(_Request) :-
    current_state_id(State_id),
    game_state(State_id, State),
    reply_json_dict(State).

get_board(_Request) :- 
    board_positions(Board), 
    reply_json_dict(Board).

get_config(_Request) :-
    hexagon_side(Side),
    hexagon_width(Width),
    hexagon_height(Height),
    reply_json_dict(_{
        hexagon_side: Side,
        hexagon_width: Width, 
        hexagon_height: Height
    }).

get_possible_moves_handler(Request) :-
    current_state_id(State_id),
    member(search(Search), Request),
    member(x_grid=XAtom, Search), 
    member(y_grid=YAtom, Search),
    atom_number(XAtom, X),
    atom_number(YAtom, Y),
    get_possible_moves(State_id, X, Y, Moves, _),
    reply_json_dict(_{possible_moves: Moves}).
get_possible_moves_handler(_Request) :-
    reply_json_dict(_{possible_moves: []}).

move_piece_handler(Request) :-
    current_state_id(State_id),
    piece(State_id, _, _, white, _),
    piece(State_id, _, _, black, _),
    http_read_json_dict(Request, Data),
    X = Data.get(x),
    Y = Data.get(y),
    X_move = Data.get(x_move),
    Y_move = Data.get(y_move),
    make_move(State_id, X, Y, X_move, Y_move, State_id_new),
    cut_branches(State_id, State_id_new),
    update_current_state_id(State_id_new),
    game_state(State_id_new, State),
    reply_json_dict(State).
move_piece_handler(_Request) :-
    current_state_id(State_id),
    game_state(State_id, State),
    reply_json_dict(State).

reset_game(_Request) :- 
    initialize_game,
    current_state_id(State_id),
    game_state(State_id, State),
    reply_json_dict(State).

bot_move_handler(_Request) :-
    current_state_id(State_id),
    piece(State_id, _, _, white, _),
    piece(State_id, _, _, black, _),
    bot_move(State_id_new),
    game_state(State_id_new, State),
    reply_json_dict(State).
bot_move_handler(_Request) :-
    current_state_id(State_id),
    game_state(State_id, State),
    reply_json_dict(State).

server(Port) :- 
    initialize_game,
    enable_cors, 
    http_server(http_dispatch, [port(Port)]).

enable_cors :- set_setting(http:cors, [*]).
