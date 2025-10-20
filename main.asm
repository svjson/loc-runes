*=$0801
; 10 SYS 2064
.byte $0c, $08, $0a, $00, $9e, $20
.byte $32, $30, $36, $34, $00, $00, $00

SCREEN_RAM = $0400
SPRITE_POINTERS = SCREEN_RAM + $3f8
SPRITE_DATA = SCREEN_RAM + 7168
GUESS_TEXT_OFFSET = 870
GUESS_TEXT_POS = SCREEN_RAM + GUESS_TEXT_OFFSET

current_level = $1800
rune_count = $1801
color_count = $1802
attempts_left = $1803
attempt = $1804
focus_pegs = $1805
glimmer_pegs = $1806
player_score = $1807
rune_colors = $1808
rune_color_0 = $1808
rune_color_1 = $1809
rune_color_2 = $180a
rune_color_3 = $180b
rune_color_4 = $180c
first_rune_x = $180d
selected_rune = $180e
move_cooldown = $180f
rune_color = $1810
correct_rune_colors = $1811
correct_rune_color_0 = $1811
correct_rune_color_1 = $1812
correct_rune_color_2 = $1813
correct_rune_color_3 = $1814
correct_rune_color_4 = $1815

*=$0810
entrypoint:
                    jsr clearscreen

                    lda #$00                   ; Set black screen/border color
                    sta $d020
                    lda #$09
                    sta $d021

                    lda $d018                  ; Use character data at $2000
                    and #%11110011
                    ora #%00001000
                    sta $d018

                    lda $d016                  ; Set multicolor mode
                    ora #%00010000
                    sta $d016

                    jsr draw_ui_frame
                    jsr init_new_game
                    jsr init_correct_rune_pattern

                    jsr draw_empty_guesses

                    ldx #$01
                    jsr draw_GUESS
                    lda #$01
                    sta $d800 + GUESS_TEXT_OFFSET-1;

                    lda first_rune_x
                    ldy #$14
                    jsr draw_player_runes


                    lda #$80
                    sta marker_ff_done+1
                    lda #$81
                    sta marker_ff_rpart+1
                    jsr draw_rune_cursor


; +------------------------------+
; | MAIN                         |
; | main                         |
; +------------------------------+
; | Ancient Runes Game main loop |
; +------------------------------+
main:
                    lda $d012
                    cmp #$ff
                    bne main
                    lda #$00
                    cmp move_cooldown
                    beq main_do_iter
                    dec move_cooldown
                    jmp main

main_do_iter:
                    jsr read_joystick

                    bcs check_movement

                    lda selected_rune
                    cmp #$ff
                    beq fire_btn_cycle_color

                    ldy #$ff
                    jmp vert_color_cycle

fire_btn_cycle_color:
                    jmp submit_rune_guess

check_movement      cpx #$00                   ;; Check for horizontal movement
                    beq no_rune_cursor_move

                    lda #$10
                    sta move_cooldown

                    txa                        ;; X is either #$ff(left) or #$01(right)
                    pha                        ;; Store X temporarily on the stack

                    jsr clear_rune_cursor      ;; Clear the current cursor/marker

                    pla                        ;; Retrieve X movement from stack
                    clc                        ;; Add modifier to selected_rune
                    adc selected_rune
                    sta selected_rune

                    cmp #$fe
                    beq select_last_color

                    cmp rune_count             ;; If selected_rune < rune_count
                    bcc select_COLOR           ;; just select that rune
                    beq select_GUESS           ;; or == then select the GUESS option

                    cmp #$ff                   ;; If selected_rune == $ff
                    beq select_GUESS           ;; we have moved to the GUESS potion

                    cmp rune_count             ;; If selected_rune == rune_count
                    beq select_GUESS           ;; we should move to the GUESS option
                    bmi select_COLOR


select_last_color   ldx rune_count
                    dex
                    stx selected_rune
                    jmp select_COLOR


rune_cursor_last_pos:
.byte $00

select_GUESS        lda #$ff
                    sta selected_rune

                    ldx #$07
                    jsr draw_GUESS

                    lda #$1f
                    sta GUESS_TEXT_POS-1

                    jmp main

select_COLOR        lda #$80
                    sta marker_ff_done+1
                    lda #$81
                    sta marker_ff_rpart+1
                    lda selected_rune
                    jsr draw_rune_cursor

rune_move_cont      jmp main
no_rune_cursor_move
                    cpy #$00
                    beq rune_move_cont

vert_color_cycle    ldx selected_rune
                    tya
                    eor #$fe
                    clc
                    adc rune_colors,x
                    bmi rune_color_to_max

                    cmp color_count
                    bpl rune_color_to_zero

                    jmp set_rune_color

rune_color_to_zero  lda #$00
                    jmp set_rune_color

rune_color_to_max   lda rune_count
                    sec
                    sbc #$01

set_rune_color      sta rune_colors,x

                    tay
                    lda rune_color_table,y
                    sta rune_color

                    lda #$15
                    sta move_cooldown

                    lda first_rune_x
                    ldy #$14
                    jsr draw_player_runes
                    jmp main


; +-------------------+
; | SUBMIT RUNE GUESS |
; | submit_rune_guess |
; +-------------------+
; |                   |
; +-------------------+
; | Arguments:        |
; +-------------------+
; |                   |
; +-------------------+
submit_rune_guess:
                    jsr calculate_rune_pegs

                    ldx attempt
                    lda guess_pos_table_x,x
                    ldy guess_pos_table_y,x
                    jsr draw_player_runes

                    iny
                    iny
                    ldx focus_pegs
output_focus_pegs   cpx #$00
                    beq focus_pegs_done
                    lda #$1f
                    sta ($03),y
                    lda #$01
                    sta ($05),y
                    iny
                    dex
                    jmp output_focus_pegs

focus_pegs_done     ldx glimmer_pegs

output_glimmer_pegs cpx #$00
                    beq glimmer_pegs_done

                    lda #$1f
                    sta ($03),y
                    lda #$00
                    sta ($05),y
                    iny
                    dex
                    jmp output_glimmer_pegs

glimmer_pegs_done   inc attempt

                    lda #$15
                    sta move_cooldown

                    jmp main


; +---------------------+
; | CALCULATE RUNE PEGS |
; | calculate_rune_pegs |
; +---------------------+
; |                     |
; +---------------------+
; | Arguments:          |
; +---------------------+
; |                     |
; +---------------------+
; | Returns:            |
; +---------------------+
; |                     |
; +---------------------+
rune_pos_counted .byte $00, $00, $00, $00, $00

calculate_rune_pegs:
                    lda #$00
                    sta focus_pegs
                    sta glimmer_pegs
                    ldx rune_count

clear_countpos_loop dex
                    sta rune_pos_counted,x
                    cpx #$00
                    bne clear_countpos_loop

                    dex
mk_correct_pos_loop inx
                    cpx rune_count
                    beq mk_corr_loop_done

                    lda rune_colors, x
                    cmp correct_rune_colors, x
                    bne mk_correct_pos_loop

                    inc focus_pegs
                    lda #$ff
                    sta rune_pos_counted,x
                    jmp mk_correct_pos_loop

mk_corr_loop_done   ldy #$ff

incorr_outer_loop   ldx #$ff
                    iny
                    cpy rune_count
                    beq incorr_outer_done

                    lda rune_pos_counted,y
                    bmi incorr_outer_loop

mk_incorr_pos_loop  inx
                    cpx rune_count
                    beq mk_incorr_loop_done

                    lda rune_pos_counted,x
                    bmi mk_incorr_pos_loop

                    lda rune_colors,y
                    cmp correct_rune_colors,x

                    bne mk_incorr_pos_loop

                    inc glimmer_pegs
                    lda #$ff
                    sta rune_pos_counted,x

mk_incorr_loop_done jmp incorr_outer_loop
incorr_outer_done   rts

; +------------------------------------------------------------+
; | DRAW RUNE CURSOR                                           |
; | draw_rune_cursor                                           |
; +------------------------------------------------------------+
; | Draw the cursor for Ancient Runes, either the color marker |
; | or the regular menu cursor at GUESS                        |
; +------------------------------------------------------------+
; | Arguments:                                                 |
; +------------------------------------------------------------+
; |                                                            |
; +------------------------------------------------------------+
; | Returns:                                                   |
; +------------------------------------------------------------+
; |                                                            |
; +------------------------------------------------------------+
draw_rune_cursor:
                    lda screen_row_lo+$16
                    sta $03
                    sta $05
                    lda screen_row_hi+$16
                    sta $04
                    lda color_ram_hi+$16
                    sta $06

                    lda first_rune_x
                    sta char_value

                    ldx #$00
marker_ff_loop      cpx selected_rune
                    beq marker_ff_done
                    lda char_value
                    clc
                    adc #$03
                    sta char_value
                    inx
                    jmp marker_ff_loop

marker_ff_done      lda #$80
                    ldy char_value
                    sta ($03),y
                    iny
marker_ff_rpart     lda #$81
                    sta ($03),y

                    lda #$01
                    ldy char_value
                    sta ($05),y
                    iny
                    sta ($05),y
                    rts



; +-------------------------------------------------------+
; | CLEAR RUNE CURSOR                                     |
; | clear_rune_cursor                                     |
; +-------------------------------------------------------+
; | Removes the cursor/marker underneath a player rune OR |
; | at the GUESS option                                   |
; +-------------------------------------------------------+
; | Arguments:                                            |
; +-------------------------------------------------------+
; |                                                       |
; +-------------------------------------------------------+
; | Returns:                                              |
; +-------------------------------------------------------+
; |                                                       |
; +-------------------------------------------------------+
clear_rune_cursor:
                    lda selected_rune
                    cmp #$ff
                    beq clear_GUESS_cursor

                    lda #$20
                    sta marker_ff_done+1
                    sta marker_ff_rpart+1
                    jsr draw_rune_cursor
                    rts

clear_GUESS_cursor  lda #$20
                    sta SCREEN_RAM+GUESS_TEXT_OFFSET-1

                    ldx #$01
                    jsr draw_GUESS

                    rts

rune_pos = char_value                           ; Re-use tmp var as rune pos
rune_index = char_color                         ; Re-use tmp var as rune index
rune_row .byte $00
draw_rune_colors .byte $01

draw_empty_guesses:
                    lda attempts_left
                    sta cmp_more_guesses+1

                    lda #$00
                    sta draw_rune_colors

draw_empty_g_loop
                    ldx cmp_more_guesses+1
                    dex
                    lda guess_pos_table_x,x
                    ldy guess_pos_table_y,x
                    jsr draw_player_runes
                    dec cmp_more_guesses+1
                    ldy rune_row
                    iny
                    iny
                    iny
                    sty rune_row

cmp_more_guesses    lda #$00
                    beq draw_empty_g_done
                    jmp draw_empty_g_loop

draw_empty_g_done   inc draw_rune_colors
                    rts


guess_pos_table_x:
                    .byte $03, $03, $03, $03, $03, $14, $14, $14, $14, $14, $14, $14
guess_pos_table_y:
                    .byte $03, $06, $09, $0c, $0f, $03, $06, $09, $0c, $0f, $03, $06

; +-----------------------------------------------------+
; | DRAW PLAYER RUNES                                   |
; | draw_player_runes                                   |
; +-----------------------------------------------------+
; | Draw the current state of the player's runes in the |
; | menu/cursor section                                 |
; +-----------------------------------------------------+
; | Arguments:                                          |
; +-----------------------------------------------------+
; | A - The screen column to draw the first rune at     |
; | Y - The screen row to draw the runes at             |
; +-----------------------------------------------------+
; | Returns:                                            |
; +-----------------------------------------------------+
; |                                                     |
; +-----------------------------------------------------+
draw_player_runes:
                    sty rune_row
                    sta rune_pos
                    lda #$00
                    sta rune_index

                    lda draw_rune_colors
                    beq draw_plr_set_f_clr

draw_plr_frune_clr  ldx rune_color_0
                    lda rune_color_table,x
draw_plr_set_f_clr  sta rune_color

draw_plr_init_loop  ldx rune_pos
draw_plr_runes_loop ldy rune_row
                    jsr draw_rune

                    inc rune_index
                    ldx rune_index

                    lda draw_rune_colors
                    beq draw_plr_set_l_clr

                    lda rune_colors,x
                    tax
                    lda rune_color_table,x
draw_plr_set_l_clr  sta rune_color
                    lda rune_index
                    cmp rune_count
                    beq draw_plr_runes_done

                    lda rune_pos
                    clc
                    adc #$03
                    sta rune_pos
                    tax
                    jmp draw_plr_runes_loop

draw_plr_runes_done:
                    rts


; +---------------------+
; | DRAW RUNE           |
; | draw_rune           |
; +---------------------+
; | Draw rune to screen |
; +---------------------+
; | Arguments:          |
; +---------------------+
; |                     |
; +---------------------+
; | Returns:            |
; +---------------------+
; |                     |
; +---------------------+

draw_rune:
                    lda screen_row_lo, y
                    sta $03
                    sta $05

                    lda screen_row_hi, y
                    sta $04
                    lda color_ram_hi, y
                    sta $06

                    txa
                    tay
                    lda #$40
                    sta ($03),y
                    lda rune_color
                    sta ($05), y

                    iny
                    lda #$41
                    sta ($03),y
                    lda rune_color
                    sta ($05), y

                    tya
                    clc
                    adc #$27
                    tay

                    lda #$60
                    sta ($03),y
                    lda rune_color
                    sta ($05), y

                    iny
                    lda #$61
                    sta ($03),y
                    lda rune_color
                    sta ($05), y

                    rts


; +-----------------------------------------------------+
; | DRAW GUESS                                          |
; | draw_GUESS                                          |
; +-----------------------------------------------------+
; | Draw the GUESS menu option with the color specified |
; | by `x`                                              |
; +-----------------------------------------------------+
; | Arguments:                                          |
; +-----------------------------------------------------+
; | x - The color to draw the GUESS text with           |
; +-----------------------------------------------------+
draw_GUESS:
                    lda #$07
                    sta GUESS_TEXT_POS
                    lda #$15
                    sta GUESS_TEXT_POS+1
                    lda #$05
                    sta GUESS_TEXT_POS+2
                    lda #$13
                    sta GUESS_TEXT_POS+3
                    sta GUESS_TEXT_POS+4

                    txa
                    sta $d800 + GUESS_TEXT_OFFSET
                    sta $d800 + GUESS_TEXT_OFFSET + 1
                    sta $d800 + GUESS_TEXT_OFFSET + 2
                    sta $d800 + GUESS_TEXT_OFFSET + 3
                    sta $d800 + GUESS_TEXT_OFFSET + 4
                    rts


; +------------------------------------------+
; | INIT NEW GAME                            |
; | init_new_game                            |
; +------------------------------------------+
; | Start a new game at level 0 with score 0 |
; +------------------------------------------+
; | Arguments:                               |
; +------------------------------------------+
; |                                          |
; +------------------------------------------+
; | Returns:                                 |
; +------------------------------------------+
; |                                          |
; +------------------------------------------+
init_new_game:
                    lda #$00
                    sta current_level
                    sta attempt
                    sta player_score
                    sta rune_color_0
                    sta rune_color_1
                    sta rune_color_2
                    sta rune_color_3
                    sta rune_color_4
                    sta move_cooldown

                    jsr load_level

                    rts

; +------------------------------------------------------------+
; | LOAD LEVEL                                                 |
; | load_level                                                 |
; +------------------------------------------------------------+
; | Load the level data of the level number in `current_level` |
; +------------------------------------------------------------+
; | Arguments:                                                 |
; +------------------------------------------------------------+
; | `current_level`                                            |
; +------------------------------------------------------------+
; | Modifies:                                                  |
; +------------------------------------------------------------+
; | `rune_count`, `color_count`, `attempts_left`               |
; +------------------------------------------------------------+
load_level:
                    lda #$00
                    sta selected_rune
                    tax

test_next_level     cpx current_level
                    beq found_level_start

                    clc
                    adc #$04
                    inx
                    jmp test_next_level

found_level_start   tax
                    lda level_data_table, x
                    sta rune_count

                    lda level_data_table+1, x
                    sta color_count

                    lda level_data_table+2, x
                    sta attempts_left

                    lda level_data_table+3, x
                    sta first_rune_x
                    rts

init_correct_rune_pattern:
                    lda #$03
                    sta correct_rune_color_0
                    lda #$01
                    sta correct_rune_color_1
                    lda #$02
                    sta correct_rune_color_2
                    lda #$04
                    sta correct_rune_color_3
                    lda #$00
                    sta correct_rune_color_4
                    rts

; +---------------------------------------+
; | CLEARSCREEN                           |
; | clearscreen                           |
; +---------------------------------------+
; | Clear the screen memory at SCREEN_RAM |
; +---------------------------------------+
clearscreen:
                    ldy #$fa
                    lda #$20
clearscreen_loop    sta SCREEN_RAM-1, y
                    sta SCREEN_RAM-1+250, y
                    sta SCREEN_RAM-1+500, y
                    sta SCREEN_RAM-1+750, y
                    dey
                    bne clearscreen_loop
                    rts


rune_color_table:
.byte $02, $06, $07, $05, $04

level_data_table:
.byte $04, $05, $08, $10
.byte $03, $04, $06, $10
.byte $03, $05, $07, $10
.byte $04, $03, $09, $0f

.include "../loreofcairn/screen.asm"
.include "../loreofcairn/interface.asm"
.include "../loreofcairn/input.asm"

*=$2000
.binary "gfx/runes-charset.bin"
