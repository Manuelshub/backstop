package meter

import (
	"encoding/base64"
	"strings"
	"testing"
)

func TestDescribeStates(t *testing.T) {
	cases := []struct {
		bps, thr int64
		want     string
	}{
		{10400, 5000, "104% backed, fully backed"},
		{10000, 5000, "100% backed, fully backed"},
		{6200, 5000, "62% backed, above the 50% payout line"},
		{5000, 5000, "50% backed, above the 50% payout line"},
		{4999, 5000, "49% backed, below the 50% payout line"},
		{0, 5000, "0% backed, below the 50% payout line"},
		{40, 5000, "0.4% backed, below the 50% payout line"},
	}
	for _, c := range cases {
		if got := Describe(c.bps, c.thr); got != c.want {
			t.Errorf("Describe(%d,%d) = %q, want %q", c.bps, c.thr, got, c.want)
		}
	}
}

func TestColorMatchesStatus(t *testing.T) {
	if Color(10000, 5000) != ColorHealthy || Color(9999, 5000) != ColorAtRisk || Color(4999, 5000) != ColorBelow {
		t.Fatal("colour bands wrong")
	}
}

func decode(t *testing.T, md string) string {
	i := strings.Index(md, "base64,")
	if !strings.HasPrefix(md, "![") || i < 0 || !strings.HasSuffix(md, ")") {
		t.Fatalf("not a markdown data image: %.60q", md)
	}
	raw, err := base64.StdEncoding.DecodeString(md[i+7 : len(md)-1])
	if err != nil {
		t.Fatalf("bad base64: %v", err)
	}
	return string(raw)
}

func TestMeterSVG(t *testing.T) {
	// Fill width follows backing, clamped to the track; alt text is the description.
	md := Large(6200, 5000)
	if !strings.HasPrefix(md, "![62% backed, above the 50% payout line](data:image/svg+xml;base64,") {
		t.Fatalf("alt/prefix wrong: %.90q", md)
	}
	svg := decode(t, md)
	if !strings.Contains(svg, `width="342"`) || !strings.Contains(svg, ColorAtRisk) {
		t.Errorf("62%% fill should be 342px amber: %s", svg)
	}
	if !strings.Contains(decode(t, Large(25000, 5000)), `width="552" height="26" rx="13" fill="`+ColorHealthy) {
		t.Error("over-100% must clamp to the full track")
	}
	// 0% draws no fill bar, but the track itself turns red: a drained
	// contract must read as an alarm, not as an empty grey bar.
	zero := decode(t, Small(0, 5000))
	if strings.Count(zero, "<rect") != 2 || !strings.Contains(zero, `fill="`+ColorBelow+`" fill-opacity="0.22"`) {
		t.Errorf("0%% must be a red track plus tick, no fill: %s", zero)
	}
	if strings.Contains(decode(t, Small(10000, 5000)), ColorBelow) || strings.Contains(decode(t, Small(6200, 5000)), ColorBelow) {
		t.Error("red is only for below the payout line")
	}
	if big := decode(t, Large(0, 5000)); !strings.Contains(big, ">BELOW PAYOUT LINE<") || !strings.Contains(big, `fill="`+ColorBelow+`">BELOW`) {
		t.Errorf("large 0%% meter needs a red BELOW PAYOUT LINE tag: %s", big)
	}
	if !strings.Contains(decode(t, Large(10000, 5000)), ">FULLY BACKED<") || !strings.Contains(decode(t, Large(6200, 5000)), ">AT RISK<") {
		t.Error("status tags")
	}
	if Bar(5000, 5000, 10) != "▕█████░░░░░▏" {
		t.Errorf("bar: %s", Bar(5000, 5000, 10))
	}
}

func TestFormat(t *testing.T) {
	cases := map[int64]string{
		1_240_000_000: "1,240 GNOT",
		410_959:       "0.41 GNOT",
		5_000:         "<0.01 GNOT",
		0:             "0 GNOT",
		-2_500_000:    "-2.5 GNOT",
	}
	for in, want := range cases {
		if got := Gnot(in); got != want {
			t.Errorf("Gnot(%d) = %q, want %q", in, got, want)
		}
	}
	if PctFine(6154) != "61.54%" || PctFine(5000) != "50%" || PctFine(6150) != "61.5%" {
		t.Error("PctFine")
	}
}
