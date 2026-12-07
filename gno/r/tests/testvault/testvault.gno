// Package testvault is a TEST-ONLY vault (never deployed) with a
// controllable drain and a "broken" switch, used to exercise Backstop's
// rules scenario by scenario (SPEC §17).
package testvault

import (
	"chain"
	"chain/banker"
	"chain/runtime/unsafe"

	"gno.land/p/nt/avl/v0"
	backstop "gno.land/r/nym-backstop001/backstop/v2"
)

var (
	balances = avl.NewTree()
	broken   bool
	self     string
)

func init(cur realm) {
	self = cur.PkgPath()
	backstop.Register(cross(cur), "Test Vault", "demo")
}

func Deposit(cur realm) {
	if broken {
		panic("testvault: broken")
	}
	who := unsafe.OriginCaller()
	amt := unsafe.OriginSend().AmountOf("ugnot")
	balances.Set(who.String(), BalanceOf(who)+amt)
	backstop.OnDeposit(cross(cur), amt)
}

func Withdraw(cur realm, amt int64) {
	if broken {
		panic("testvault: broken")
	}
	who := unsafe.OriginCaller()
	bal := BalanceOf(who)
	if amt <= 0 || amt > bal {
		panic("testvault: insufficient balance")
	}
	balances.Set(who.String(), bal-amt)
	banker.NewBanker(banker.BankerTypeRealmSend, cur).SendCoins(cur.Address(), who, chain.Coins{{"ugnot", amt}})
	backstop.OnWithdraw(cross(cur), amt)
}

// Drain moves coins out without any hook (an exploit). Works even when broken.
func Drain(cur realm, amt int64, to address) {
	banker.NewBanker(banker.BankerTypeRealmSend, cur).SendCoins(cur.Address(), to, chain.Coins{{"ugnot", amt}})
}

// RawWithdrawHook reports a withdrawal of any amount without moving coins,
// so tests can hit OnWithdraw with values a real vault would never send (T14).
func RawWithdrawHook(cur realm, amt int64) { backstop.OnWithdraw(cross(cur), amt) }

// SetBroken makes every normal vault function panic.
func SetBroken(cur realm, on bool) { broken = on }

func BalanceOf(who address) int64 {
	v := balances.Get(who.String())
	if v == nil {
		return 0
	}
	return v.(int64)
}
