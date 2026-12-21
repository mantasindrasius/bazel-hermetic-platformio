// gen_esp32part writes the ESP32 partition table binary of a partition CSV.
//
// Usage: gen_esp32part <partitions.csv> <partitions.bin>
package main

import (
	"fmt"
	"os"

	"github.com/mantasindrasius/bazel-hermetic-platformio/platformio/esppart"
)

func main() {
	if len(os.Args) != 3 {
		fmt.Fprintln(os.Stderr, "usage: gen_esp32part <partitions.csv> <partitions.bin>")
		os.Exit(2)
	}
	csv, err := os.ReadFile(os.Args[1])
	if err != nil {
		fmt.Fprintln(os.Stderr, "gen_esp32part:", err)
		os.Exit(1)
	}
	table, err := esppart.FromCSV(csv)
	if err != nil {
		fmt.Fprintf(os.Stderr, "gen_esp32part: %s: %v\n", os.Args[1], err)
		os.Exit(1)
	}
	if err := os.WriteFile(os.Args[2], table, 0o644); err != nil {
		fmt.Fprintln(os.Stderr, "gen_esp32part:", err)
		os.Exit(1)
	}
}
