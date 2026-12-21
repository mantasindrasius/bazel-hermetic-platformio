// hex2uf2 writes the UF2 image of an Intel HEX file.
//
// Usage: hex2uf2 --family <id> <in.hex> <out.uf2>
package main

import (
	"flag"
	"fmt"
	"os"
	"strconv"

	"github.com/mantasindrasius/bazel-hermetic-platformio/platformio/uf2"
)

func main() {
	family := flag.String("family", "0", "UF2 family id (e.g. 0xADA52840); 0 writes no family")
	flag.Parse()
	if flag.NArg() != 2 {
		fmt.Fprintln(os.Stderr, "usage: hex2uf2 --family <id> <in.hex> <out.uf2>")
		os.Exit(2)
	}
	id, err := strconv.ParseUint(*family, 0, 32)
	if err != nil {
		fmt.Fprintf(os.Stderr, "hex2uf2: bad --family %q: %v\n", *family, err)
		os.Exit(2)
	}
	in, err := os.ReadFile(flag.Arg(0))
	if err != nil {
		fmt.Fprintln(os.Stderr, "hex2uf2:", err)
		os.Exit(1)
	}
	out, err := uf2.FromHex(in, uint32(id))
	if err != nil {
		fmt.Fprintf(os.Stderr, "hex2uf2: %s: %v\n", flag.Arg(0), err)
		os.Exit(1)
	}
	if err := os.WriteFile(flag.Arg(1), out, 0o644); err != nil {
		fmt.Fprintln(os.Stderr, "hex2uf2:", err)
		os.Exit(1)
	}
}
