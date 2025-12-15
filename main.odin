package main

import "core:fmt"
import "core:math"
import "core:slice"
import rl "vendor:raylib"

ROWS          :: 8
COLS          :: 8
CELL_SIZE     :: 75
SCREEN_WIDTH  :: COLS * CELL_SIZE
SCREEN_HEIGHT :: ROWS * CELL_SIZE

Turn :: enum byte { WHITE, BLACK }
Team :: enum byte { WHITE, BLACK }
Type :: enum byte { NONE, ROOK, KNIGHT, BISHOP, QUEEN, KING, PAWN }
Piece :: struct {
	team: Team,
	type: Type,
	index: [2]i32
}

board: [ROWS][COLS]i8
current_turn: Turn = .WHITE

show_debug: bool = false

calculate_possible_moves :: proc(selected_piece: Piece, possible_moves: ^[dynamic][2]i32) {
	clear(possible_moves)

	straight_and_diagonal_moves :: proc(piece: Piece, possible: ^[dynamic][2]i32, directions: ^[4][2]i32) {
		finished: bool = false

		for !finished {
			still_has_moves: bool = false

			for &direction in directions {
				if direction != 0 {
					still_has_moves = true

					dx := piece.index.y + direction.x
					dy := piece.index.x + direction.y

					if dx >= 0 && dx < COLS && dy >= 0 && dy < ROWS {
						if board[dx][dy] == 0 {
							if direction.x != 0 do direction.x += direction.x < 0 ? -1 : 1
							if direction.y != 0 do direction.y += direction.y < 0 ? -1 : 1

							append(possible, [2]i32{dy, dx})
						} else {
							// Takes
							if board[dx][dy] < 0 && current_turn == .WHITE {
								append(possible, [2]i32{dy, dx})
							} else if board[dx][dy] > 0 && current_turn == .BLACK {
								append(possible, [2]i32{dy, dx})
							}
							direction = 0
						}
					} else do direction = 0
				}
			}

			finished = !still_has_moves
		}
	}

	knight_moves :: proc(piece: Piece, possible: ^[dynamic][2]i32) {
		directions: [4][2]i32 = { {0, -2}, {0, +2}, {-2, 0}, {+2, 0} }

		for direction in directions {
			move := piece.index + direction

			for i in -1..=i32(1) {
				if i == 0 do continue

				dx := move.x + (direction.x == 0 ? i : 0)
				dy := move.y + (direction.y == 0 ? i : 0)

				if dx >= 0 && dx < COLS && dy >= 0 && dy < ROWS {
					if board[dy][dx] == 0 do append(possible, [2]i32{dx, dy})
					else {
						// Takes
						if board[dy][dx] < 0 && current_turn == .WHITE {
							append(possible, [2]i32{dx, dy})
						} else if board[dy][dx] > 0 && current_turn == .BLACK {
							append(possible, [2]i32{dx, dy})
						}
					}
				}
			}
		}
	}

	king_moves :: proc(piece: Piece, possible: ^[dynamic][2]i32) {
		for y in -1..=i32(1) {
			for x in -1..=i32(1) {
				if x == 0 && y == 0 do continue

				dx := x + piece.index.x
				dy := y + piece.index.y

				if dx >= 0 && dx < COLS && dy >= 0 && dy < ROWS {
					if board[dy][dx] == 0 {
						append(possible, [2]i32{dx, dy})
					} else {
						// Takes
						if board[dy][dx] < 0 && current_turn == .WHITE {
							append(possible, [2]i32{dx, dy})
						} else if board[dy][dx] > 0 && current_turn == .BLACK {
							append(possible, [2]i32{dx, dy})
						}
					}
				}
			}
		}
	}

	pawn_moves :: proc(piece: Piece, possible: ^[dynamic][2]i32) {
		move := [2]i32{piece.index.x, piece.index.y + (piece.team == .BLACK ? 1 : -1)}

		{ // Takes
			takes: [2][2]i32 = { move + {+1, 0}, move + {-1, 0} }

			for take in takes {
				if take.x >= 0 && take.x < COLS && take.y >= 0 && take.y < ROWS {
					if board[take.y][take.x] != 0 {
						// Takes
						if board[take.y][take.x] < 0 && current_turn == .WHITE {
							append(possible, [2]i32{take.x, take.y})
						} else if board[take.y][take.x] > 0 && current_turn == .BLACK {
							append(possible, [2]i32{take.x, take.y})
						}
					}
				}
			}
		}

		if move.x >= 0 && move.x < COLS && move.y >= 0 && move.y < ROWS {
			if board[move.y][move.x] == 0 do append(possible, move)
			else do return

			// First Pawn Move
			if (piece.team == .BLACK && piece.index.y == 1) ||
				(piece.team == .WHITE && piece.index.y == COLS - 2)
			{
				move = [2]i32{piece.index.x, piece.index.y + (piece.team == .BLACK ? 2 : -2)}
				if move.x >= 0 && move.x < COLS && move.y >= 0 && move.y < ROWS {
					if board[move.y][move.x] == 0 do append(possible, move)
				}
			}
		}
	}

	straight_directions: [4][2]i32 = { {0,  -1}, {+1,  0}, { 0, +1}, {-1,  0} }
	diagonal_directions: [4][2]i32 = { {-1, -1}, {+1, -1}, {-1, +1}, {+1, +1} }

	#partial switch selected_piece.type {
		case .ROOK:
			straight_and_diagonal_moves(selected_piece, possible_moves, &straight_directions)
		case .KNIGHT:
			knight_moves(selected_piece, possible_moves)
		case .BISHOP:
			straight_and_diagonal_moves(selected_piece, possible_moves, &diagonal_directions)
		case .QUEEN:
			straight_and_diagonal_moves(selected_piece, possible_moves, &straight_directions)
			straight_and_diagonal_moves(selected_piece, possible_moves, &diagonal_directions)
		case .KING:
			king_moves(selected_piece, possible_moves)
		case .PAWN:
			pawn_moves(selected_piece, possible_moves)
	}
}

main :: proc() {
	/*
		NONE   = 0
		ROOK   = 1
		KNIGHT = 2
		BISHOP = 3
		QUEEN  = 4
		KING   = 5
		PAWN   = 6

		NEGATIVE = BLACK
		POSITIVE = WHITE
	*/
	board  = {
		{-1, -2, -3, -5, -4, -3, -2, -1},
		{-6, -6, -6, -6, -6, -6, -6, -6},
		{ 0,  0,  0,  0,  0,  0,  0,  0},
		{ 0,  0,  0,  0,  0,  0,  0,  0},
		{ 0,  0,  0,  0,  0,  0,  0,  0},
		{ 0,  0,  0,  0,  0,  0,  0,  0},
		{+6, +6, +6, +6, +6, +6, +6, +6},
		{+1, +2, +3, +5, +4, +3, +2, +1}
	}

	mouse_pos: rl.Vector2
	mouse_drag_offset: rl.Vector2

	selected_piece: Piece = {}
	drag_piece: Piece = {}
	possible_moves: [dynamic][2]i32
	defer delete(possible_moves)

	rl.SetTraceLogLevel(.ERROR)
	rl.InitWindow(SCREEN_WIDTH, SCREEN_HEIGHT, "Chess")
	defer rl.CloseWindow()

	pieces_texture := rl.LoadTexture("./pieces.png")
	defer rl.UnloadTexture(pieces_texture)

	rl.SetTargetFPS(60)
	for rl.WindowShouldClose() == false {
		mouse_pos = rl.GetMousePosition()

		if rl.IsKeyPressed(.SPACE) || rl.IsKeyPressed(.ENTER) do show_debug = !show_debug

		for y in 0..<i32(ROWS) {
			dy := y * CELL_SIZE

			for x in 0..<i32(COLS) {
				dx := x * CELL_SIZE

				piece: Piece = {
					team = board[y][x] < 0 ? .BLACK : .WHITE,
					type = Type(math.abs(board[y][x])),
					index = {x, y}
				}

				if rl.IsMouseButtonPressed(.LEFT) && board[y][x] != 0 && u8(current_turn) == u8(piece.team) {
					if i32(mouse_pos.x) / CELL_SIZE == x && i32(mouse_pos.y) / CELL_SIZE == y {
						selected_piece = piece
						drag_piece = piece

						mouse_drag_offset = [2]f32{f32(dx), f32(dy)} - mouse_pos

						calculate_possible_moves(selected_piece, &possible_moves)
					}
				}
			}
		}

		if rl.IsMouseButtonPressed(.LEFT) && drag_piece != {} {
			board[selected_piece.index.y][selected_piece.index.x] = 0
		} else if rl.IsMouseButtonReleased(.LEFT) && drag_piece != {} {
			drag_piece = {}
			board[selected_piece.index.y][selected_piece.index.x] = i8(selected_piece.type) * (selected_piece.team == .BLACK ? -1 : 1)
		}

		for move in possible_moves {
			if rl.IsMouseButtonPressed(.LEFT) || rl.IsMouseButtonReleased(.LEFT) {
				if i32(mouse_pos.x) / CELL_SIZE == move.x && i32(mouse_pos.y) / CELL_SIZE == move.y {
					board[move.y][move.x] = board[selected_piece.index.y][selected_piece.index.x]
					board[selected_piece.index.y][selected_piece.index.x] = 0

					{ // Pawn Promotion
						value := board[move.y][move.x]
						if math.abs(value) == 6 {
							if      value < 0 && move.y == ROWS - 1 do board[move.y][move.x] = value / 6 * 4
							else if value > 0 && move.y == 0        do board[move.y][move.x] = value / 6 * 4
						}
					}

					selected_piece = {}
					clear(&possible_moves)
					current_turn = Turn((u8(current_turn) + 1) % 2)
					break
				}
			}
		}

		rl.BeginDrawing()
		rl.ClearBackground(rl.RAYWHITE)

		for y in 0..<i32(ROWS) {
			dy := y * CELL_SIZE

			for x in 0..<i32(COLS) {
				dx := x * CELL_SIZE
				color: rl.Color = rl.LIGHTGRAY

				if x & 1 == 0 && y & 1 == 0 do color = rl.GRAY
				if x & 1 != 0 && y & 1 != 0 do color = rl.GRAY

				rl.DrawRectangle(dx, dy, CELL_SIZE, CELL_SIZE, color)

				if board[y][x] != 0 {
					sx: i32 = 56
					sy: i32 = 58

					tx := f32(math.abs(board[y][x]) - 1) * f32(sx)
					ty := f32((board[y][x] < 0 ? 0 : 1) * f32(sy))
					rl.DrawTextureRec(pieces_texture, {tx, ty, f32(sx), f32(sy)}, {f32(dx + (CELL_SIZE-sx)/2), f32(dy + (CELL_SIZE-sy)/2)}, rl.WHITE)

					if slice.contains(possible_moves[:], [2]i32{x, y}) {
						rl.DrawRectangleLinesEx({f32(dx), f32(dy), f32(CELL_SIZE), f32(CELL_SIZE)}, 5, rl.RED)
					}
				}

				if selected_piece != {} {
					rl.DrawRectangleLines(selected_piece.index.x * CELL_SIZE, selected_piece.index.y * CELL_SIZE, CELL_SIZE, CELL_SIZE, rl.BLUE)
				}

				if i32(mouse_pos.x) / CELL_SIZE == x && i32(mouse_pos.y) / CELL_SIZE == y {
					rl.DrawRectangleLines(dx, dy, CELL_SIZE, CELL_SIZE, rl.BLACK)
				}

				if show_debug {
					rl.DrawText(fmt.caprint(x, y), dx, dy, 20, rl.RED)
				}
			}
		}

		for move in possible_moves {
			if board[move.y][move.x] != 0 do continue

			dx := move.x * CELL_SIZE + CELL_SIZE / 2
			dy := move.y * CELL_SIZE + CELL_SIZE / 2

			rl.DrawCircle(dx, dy, CELL_SIZE * 0.1, rl.GREEN)
			rl.DrawCircleLines(dx, dy, CELL_SIZE * 0.1, rl.DARKGREEN)
		}

		if drag_piece != {} {
			sx: i32 = 56
			sy: i32 = 58

			tx := f32(u8(drag_piece.type) - 1) * f32(sx)
			ty := f32((drag_piece.team == .BLACK ? 0 : 1) * f32(sy))
			rl.DrawTextureRec(
				pieces_texture,
				{tx, ty, f32(sx), f32(sy)},
				mouse_pos + mouse_drag_offset + {f32((CELL_SIZE-sx)/2), f32((CELL_SIZE-sy)/2)},
				rl.WHITE)
		}

		{ // Take Line
			start_pos, end_pos: rl.Vector2

			if current_turn == .BLACK {
				start_pos = {0, 0}
				end_pos = {f32(COLS*CELL_SIZE), 0}
			} else {
				start_pos = {0, f32(ROWS*CELL_SIZE)}
				end_pos = {f32(COLS*CELL_SIZE), f32(ROWS*CELL_SIZE)}
			}

			rl.DrawLineEx(start_pos, end_pos, 10, rl.BLUE)
		}

		rl.EndDrawing()
	}
}