package uf2

import (
	"encoding/binary"
	"testing"
)

const minimalHex = ":020000040002F8\n" +
	":10600000000102030405060708090A0B0C0D0E0F18\n" +
	":00000001FF\n"

func word(b []byte, i int) uint32 { return binary.LittleEndian.Uint32(b[4*i:]) }

func TestOneBlockAtTheExtendedAddress(t *testing.T) {
	out, err := FromHex([]byte(minimalHex), 0xADA52840)
	if err != nil {
		t.Fatal(err)
	}
	if len(out) != 512 {
		t.Fatalf("len = %d, want 512", len(out))
	}
	want := []uint32{0x0A324655, 0x9E5D5157, 0x2000, 0x26000, 256, 0, 1, 0xADA52840}
	for i, w := range want {
		if got := word(out, i); got != w {
			t.Errorf("header word %d = %#x, want %#x", i, got, w)
		}
	}
	for i := 0; i < 16; i++ {
		if out[32+i] != byte(i) {
			t.Errorf("payload[%d] = %#x, want %#x", i, out[32+i], i)
		}
	}
	if out[32+16] != 0xff || out[32+255] != 0xff {
		t.Errorf("unwritten payload bytes are not 0xFF")
	}
	if out[32+256] != 0 || out[507] != 0 {
		t.Errorf("block padding is not zero")
	}
	if got := binary.LittleEndian.Uint32(out[508:]); got != 0x0AB16F30 {
		t.Errorf("end magic = %#x", got)
	}
}

func TestNoFamilyClearsTheFlag(t *testing.T) {
	out, err := FromHex([]byte(minimalHex), 0)
	if err != nil {
		t.Fatal(err)
	}
	if word(out, 2) != 0 || word(out, 7) != 0 {
		t.Errorf("flags %#x family %#x, want 0 0", word(out, 2), word(out, 7))
	}
}

func TestDataCrossingAPageStartsANewBlock(t *testing.T) {
	// 4 bytes at 0x00FE..0x0101 cross the 0x0100 page boundary.
	hex := ":0400FE00AABBCCDDF0\r\n:00000001FF\r\n"
	out, err := FromHex([]byte(hex), 0)
	if err != nil {
		t.Fatal(err)
	}
	if len(out) != 1024 {
		t.Fatalf("len = %d, want 2 blocks", len(out))
	}
	if word(out, 3) != 0 || word(out[512:], 3) != 0x100 {
		t.Errorf("block addresses %#x %#x", word(out, 3), word(out[512:], 3))
	}
	if word(out, 6) != 2 || word(out[512:], 5) != 1 {
		t.Errorf("block numbering wrong")
	}
	if out[32+0xfe] != 0xaa || out[32+0xff] != 0xbb || out[512+32] != 0xcc || out[512+33] != 0xdd {
		t.Errorf("payload bytes misplaced")
	}
}

func TestBadChecksumFails(t *testing.T) {
	if _, err := FromHex([]byte(":0400FE00AABBCCDDF1\n"), 0); err == nil {
		t.Fatal("want an error for a bad checksum")
	}
}
