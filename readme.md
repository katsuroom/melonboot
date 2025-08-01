# melonboot

Melon game written in a 512-byte bootloader for x86 (i386).

![](screenshot.gif)

## How to Run
Build binary: `make`  
Run in QEMU: `make run`

Shift/Ctrl/Alt to move up, press any key to start the game.

## Initialization
The bootloader must fit within 512 bytes.
```python
# explicitly set to 16-bit mode, NASM default is 16-bit
BITS 16

# bios loads code into address 7c00
org 0x7c00

# code goes here
...

# fill remaining bytes with 0
times 510 - ($ - $$) db 0

# last two bytes [510] and [511] for boot signature
dw 0xAA55 
```

## VGA Graphics Mode
```python
# set video mode to vga graphics
mov ah, 0x00        # function: set mode
mov al, 0x13        # VGA mode 13: 256 colors, 320x200, 8 bits per pixel, buffer at 0xA0000
int 0x10            # video interrupt
```

## References
"Making Snake Boot Sector Game in Assembly (x86)" by Nir Lichtman  
https://www.youtube.com/watch?v=tHO5x_Ha6pE

IBM BIOS Interface Technical Reference (1987)  
https://bitsavers.trailing-edge.com/pdf/ibm/pc/ps2/PS2_and_PC_BIOS_Interface_Technical_Reference_Apr87.pdf

Linear Congruential Generator (pseudorandom)  
https://en.wikipedia.org/wiki/Linear_congruential_generator

VGA Color Palettes  
https://www.fountainware.com/EXPL/vga_color_palettes.htm

![](vgapalette.png)