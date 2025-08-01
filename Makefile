all:
	nasm -f bin src/main.asm -o boot.bin

run:
	qemu-system-i386 -drive format=raw,file=boot.bin

debug:
	# type "info registers" to print values 
	qemu-system-i386 -drive format=raw,file=boot.bin -monitor stdio