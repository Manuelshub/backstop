package backstop

import (
	"strconv"
	"strings"
	"testing"
)

// Render cost of a full board page. Anyone can list a vault, so the board
// must stay renderable when a page is full (pageSize listings, one meter
// each). The --- GAS line of TestBoardFullPageRender is the cost of one
// board render with a full page; it is recorded in EVIDENCE.
func TestBoardFullPageSetup(cur realm, t *testing.T) {
	for i := listings.Size(); i < pageSize+5; i++ {
		testing.SetRealm(testing.NewCodeRealm("gno.land/r/load/v" + strconv.Itoa(i)))
		Register(cross(cur), "Load Vault "+strconv.Itoa(i), "demo")
	}
}

func TestBoardFullPageRender(t *testing.T) {
	out := Render("")
	if n := strings.Count(out, "data:image/svg+xml"); n != pageSize+1 { // + the wugnot row
		t.Fatalf("want %d meters on a full page, got %d", pageSize+1, n)
	}
	if !strings.Contains(out, "Page 1 of 2") {
		t.Fatal("pager missing")
	}
}
