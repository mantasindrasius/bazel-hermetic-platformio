// Package uf2 converts Intel HEX images to UF2, block for block as Microsoft's
// uf2conv.py (https://github.com/microsoft/uf2) does: one 512-byte block per
// 256-byte flash page the HEX writes, unwritten bytes 0xFF, a new block each
// time the data leaves the current page, and the family id flag when a family
// is given.
package uf2

import (
	"bufio"
	"bytes"
	"encoding/binary"
	"fmt"
	"strconv"
	"strings"
)

const (
	magicStart0  = 0x0A324655 // "UF2\n"
	magicStart1  = 0x9E5D5157
	magicEnd     = 0x0AB16F30
	flagFamilyID = 0x00002000
	payloadSize  = 256
	blockSize    = 512
)

type block struct {
	addr uint32
	data [payloadSize]byte
}

// FromHex returns the UF2 image of the Intel HEX text `hex`. A zero family
// writes blocks without the family-id flag.
func FromHex(hex []byte, family uint32) ([]byte, error) {
	var blocks []*block
	var current *block
	var upper uint32
	scanner := bufio.NewScanner(bytes.NewReader(hex))
	line := 0
records:
	for scanner.Scan() {
		line++
		text := strings.TrimRight(scanner.Text(), "\r")
		if text == "" || text[0] != ':' {
			continue
		}
		rec, err := decodeRecord(text)
		if err != nil {
			return nil, fmt.Errorf("line %d: %v", line, err)
		}
		switch rec[3] {
		case 0x04: // extended linear address
			upper = (uint32(rec[4])<<8 | uint32(rec[5])) << 16
		case 0x02: // extended segment address
			upper = (uint32(rec[4])<<8 | uint32(rec[5])) << 4
		case 0x01: // end of file
			break records
		case 0x00: // data
			addr := upper + (uint32(rec[1])<<8 | uint32(rec[2]))
			for _, b := range rec[4 : len(rec)-1] {
				if current == nil || current.addr != addr&^0xff {
					current = &block{addr: addr &^ 0xff}
					for i := range current.data {
						current.data[i] = 0xff
					}
					blocks = append(blocks, current)
				}
				current.data[addr&0xff] = b
				addr++
			}
		}
	}
	if err := scanner.Err(); err != nil {
		return nil, err
	}

	out := make([]byte, 0, len(blocks)*blockSize)
	flags := uint32(0)
	if family != 0 {
		flags |= flagFamilyID
	}
	for i, b := range blocks {
		var buf [blockSize]byte
		header := []uint32{magicStart0, magicStart1, flags, b.addr, payloadSize, uint32(i), uint32(len(blocks)), family}
		for j, word := range header {
			binary.LittleEndian.PutUint32(buf[4*j:], word)
		}
		copy(buf[32:], b.data[:])
		binary.LittleEndian.PutUint32(buf[blockSize-4:], magicEnd)
		out = append(out, buf[:]...)
	}
	return out, nil
}

// decodeRecord returns the bytes of one ':'-prefixed HEX record, the checksum
// byte last.
func decodeRecord(text string) ([]byte, error) {
	hexDigits := text[1:]
	if len(hexDigits)%2 != 0 || len(hexDigits) < 10 {
		return nil, fmt.Errorf("malformed record %q", text)
	}
	rec := make([]byte, len(hexDigits)/2)
	for i := range rec {
		v, err := strconv.ParseUint(hexDigits[2*i:2*i+2], 16, 8)
		if err != nil {
			return nil, fmt.Errorf("malformed record %q: %v", text, err)
		}
		rec[i] = byte(v)
	}
	if int(rec[0])+5 != len(rec) {
		return nil, fmt.Errorf("record %q: length byte %d does not match its %d data bytes", text, rec[0], len(rec)-5)
	}
	var sum byte
	for _, b := range rec {
		sum += b
	}
	if sum != 0 {
		return nil, fmt.Errorf("record %q: bad checksum", text)
	}
	return rec, nil
}
