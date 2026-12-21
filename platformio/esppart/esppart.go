// Package esppart writes an ESP32 partition table binary from its CSV, in the
// on-flash format of ESP-IDF's gen_esp32part.py (the tool the Arduino core's
// and PlatformIO's builds run): one 32-byte entry per partition (magic
// 0x50AA, type, subtype, offset, size, 16-byte name, flags), an MD5 entry
// (0xEBEB, 14 bytes 0xFF, the MD5 of the entries), the rest of the 0xC00-byte
// table 0xFF.
//
// It covers the CSVs Arduino cores and projects use: every type/subtype name
// of the app and data types, offsets and sizes in decimal, hex or with a K/M
// suffix, an empty offset continuing after the previous partition. Flags are
// written as 0 (no `encrypted` partitions).
package esppart

import (
	"bufio"
	"bytes"
	"crypto/md5"
	"encoding/binary"
	"fmt"
	"strconv"
	"strings"
)

const tableSize = 0xC00

var types = map[string]byte{"app": 0x00, "data": 0x01}

var appSubtypes = func() map[string]byte {
	m := map[string]byte{"factory": 0x00, "test": 0x20}
	for i := 0; i < 16; i++ {
		m[fmt.Sprintf("ota_%d", i)] = byte(0x10 + i)
	}
	return m
}()

var dataSubtypes = map[string]byte{
	"ota": 0x00, "phy": 0x01, "nvs": 0x02, "coredump": 0x03,
	"nvs_keys": 0x04, "efuse": 0x05, "undefined": 0x06,
	"esphttpd": 0x80, "fat": 0x81, "spiffs": 0x82, "littlefs": 0x83,
}

func parseInt(text string) (uint32, error) {
	text = strings.TrimSpace(text)
	mult := uint64(1)
	switch {
	case strings.HasSuffix(strings.ToLower(text), "k"):
		mult, text = 1024, text[:len(text)-1]
	case strings.HasSuffix(strings.ToLower(text), "m"):
		mult, text = 1024*1024, text[:len(text)-1]
	}
	v, err := strconv.ParseUint(text, 0, 32)
	if err != nil {
		return 0, err
	}
	return uint32(v * mult), nil
}

// FromCSV returns the partition table binary of `csv`.
func FromCSV(csv []byte) ([]byte, error) {
	var table []byte
	var offset uint32
	haveOffset := false
	scanner := bufio.NewScanner(bytes.NewReader(csv))
	line := 0
	for scanner.Scan() {
		line++
		text := strings.TrimSpace(scanner.Text())
		if text == "" || strings.HasPrefix(text, "#") {
			continue
		}
		fields := strings.Split(text, ",")
		if len(fields) < 5 {
			return nil, fmt.Errorf("line %d: want name, type, subtype, offset, size; got %q", line, text)
		}
		for i := range fields {
			fields[i] = strings.TrimSpace(fields[i])
		}
		name, ptype, subtype, off, size := fields[0], fields[1], fields[2], fields[3], fields[4]
		t, ok := types[ptype]
		if !ok {
			return nil, fmt.Errorf("line %d: unknown type %q", line, ptype)
		}
		subtypes := dataSubtypes
		if ptype == "app" {
			subtypes = appSubtypes
		}
		st, ok := subtypes[subtype]
		if !ok {
			return nil, fmt.Errorf("line %d: unknown %s subtype %q", line, ptype, subtype)
		}
		if off != "" {
			v, err := parseInt(off)
			if err != nil {
				return nil, fmt.Errorf("line %d: offset: %v", line, err)
			}
			offset, haveOffset = v, true
		} else if !haveOffset {
			return nil, fmt.Errorf("line %d: the first partition needs an offset", line)
		}
		length, err := parseInt(size)
		if err != nil {
			return nil, fmt.Errorf("line %d: size: %v", line, err)
		}
		if len(name) > 16 {
			return nil, fmt.Errorf("line %d: name %q is longer than 16 bytes", line, name)
		}
		var entry [32]byte
		binary.LittleEndian.PutUint16(entry[0:], 0x50AA)
		entry[2], entry[3] = t, st
		binary.LittleEndian.PutUint32(entry[4:], offset)
		binary.LittleEndian.PutUint32(entry[8:], length)
		copy(entry[12:28], name)
		table = append(table, entry[:]...)
		offset += length
	}
	if err := scanner.Err(); err != nil {
		return nil, err
	}
	sum := md5.Sum(table)
	table = append(table, 0xEB, 0xEB)
	table = append(table, bytes.Repeat([]byte{0xFF}, 14)...)
	table = append(table, sum[:]...)
	if len(table) > tableSize {
		return nil, fmt.Errorf("%d partitions do not fit the 0x%X-byte table", len(table)/32-1, tableSize)
	}
	table = append(table, bytes.Repeat([]byte{0xFF}, tableSize-len(table))...)
	return table, nil
}
