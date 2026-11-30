package main

import (
	"encoding/binary"
	"net"
	"sync"
	"testing"
)

// fakeStun answers Binding requests on loopback, except from ignored ports
// (a socket that is broken without an error).
type fakeStun struct {
	conn   *net.UDPConn
	mu     sync.Mutex
	ignore map[int]bool
}

func startFakeStun(t *testing.T) *fakeStun {
	c, err := net.ListenUDP("udp4", &net.UDPAddr{IP: net.IPv4(127, 0, 0, 1)})
	if err != nil {
		t.Fatal(err)
	}
	f := &fakeStun{conn: c, ignore: map[int]bool{}}
	go func() {
		buf := make([]byte, 1500)
		for {
			n, from, err := c.ReadFromUDP(buf)
			if err != nil {
				return
			}
			f.mu.Lock()
			skip := f.ignore[from.Port]
			f.mu.Unlock()
			if n < 20 || skip {
				continue
			}
			resp := make([]byte, 32)
			binary.BigEndian.PutUint16(resp[0:], 0x0101)
			binary.BigEndian.PutUint16(resp[2:], 12)
			copy(resp[4:20], buf[4:20])
			binary.BigEndian.PutUint16(resp[20:], 0x0020)
			binary.BigEndian.PutUint16(resp[22:], 8)
			resp[25] = 1
			binary.BigEndian.PutUint16(resp[26:], uint16(from.Port)^uint16(stunMagic>>16))
			ip := from.IP.To4()
			for k := 0; k < 4; k++ {
				resp[28+k] = ip[k] ^ byte(uint32(stunMagic)>>(24-8*k))
			}
			c.WriteToUDP(resp, from)
		}
	}()
	t.Cleanup(func() { c.Close() })
	return f
}

func TestStunCheckTriesANewSocket(t *testing.T) {
	f := startFakeStun(t)
	servers := []string{f.conn.LocalAddr().String(), f.conn.LocalAddr().String()}
	h, err := newMuxHolder()
	if err != nil {
		t.Fatal(err)
	}
	defer h.close()

	first := h.get()
	if pub, nat := h.stunCheck(servers); pub == nil || nat != "cone" {
		t.Fatalf("first check: %v %s", pub, nat)
	}
	if h.get() != first {
		t.Fatal("a working socket was replaced")
	}

	// The socket stops getting answers: the check moves to a new socket.
	f.mu.Lock()
	f.ignore[first.port()] = true
	f.mu.Unlock()
	pub, nat := h.stunCheck(servers)
	if pub == nil || nat != "cone" {
		t.Fatalf("check after the socket broke: %v %s", pub, nat)
	}
	if h.get() == first {
		t.Fatal("no new socket")
	}
	if pub.Port != h.port() {
		t.Fatalf("public port %d, socket port %d", pub.Port, h.port())
	}
}
