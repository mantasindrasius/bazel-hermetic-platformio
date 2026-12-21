package esppart

import (
	"bytes"
	"crypto/md5"
	"encoding/binary"
	"os"
	"testing"
)

// testdata/app_ota.bin is the table gen_esp32part.py's on-flash format gives
// for testdata/app_ota.csv (an empty offset continues after app0; K suffixes).
func TestGolden(t *testing.T) {
	csv, err := os.ReadFile("testdata/app_ota.csv")
	if err != nil {
		t.Fatal(err)
	}
	want, err := os.ReadFile("testdata/app_ota.bin")
	if err != nil {
		t.Fatal(err)
	}
	got, err := FromCSV(csv)
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(got, want) {
		t.Fatalf("table differs from testdata/app_ota.bin")
	}
}

func TestLayout(t *testing.T) {
	got, err := FromCSV([]byte("nvs, data, nvs, 0x9000, 20K,\nfactory, app, factory, 0x10000, 1M,\n"))
	if err != nil {
		t.Fatal(err)
	}
	if len(got) != 0xC00 {
		t.Fatalf("len = %#x, want 0xC00", len(got))
	}
	if binary.LittleEndian.Uint16(got[32:]) != 0x50AA || got[34] != 0x00 || got[35] != 0x00 {
		t.Errorf("second entry is not app/factory")
	}
	if binary.LittleEndian.Uint32(got[36:]) != 0x10000 || binary.LittleEndian.Uint32(got[40:]) != 0x100000 {
		t.Errorf("second entry offset/size wrong")
	}
	sum := md5.Sum(got[:64])
	if got[64] != 0xEB || got[65] != 0xEB || !bytes.Equal(got[80:96], sum[:]) {
		t.Errorf("MD5 entry wrong")
	}
	if got[96] != 0xFF || got[0xBFF] != 0xFF {
		t.Errorf("table padding is not 0xFF")
	}
}

func TestErrors(t *testing.T) {
	for _, csv := range []string{
		"nvs, data, nvs, , 0x5000,\n",
		"nvs, data, bogus, 0x9000, 0x5000,\n",
		"nvs, bogus, nvs, 0x9000, 0x5000,\n",
		"nvs, data, nvs, 0x9000\n",
	} {
		if _, err := FromCSV([]byte(csv)); err == nil {
			t.Errorf("want an error for %q", csv)
		}
	}
}
