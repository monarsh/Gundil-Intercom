package main

import (
	"log"
	"net"
	"sync"
	"time"
)

// muxHolder keeps the program's current UDP socket. When no STUN server
// answers, the socket may be broken without an error (the WAN address
// changed, the system dropped its route): stunCheck then tries once more
// on a new socket. The old one stays for links still on it, then closes.
type muxHolder struct {
	mu     sync.Mutex
	cur    *udpMux
	closed bool
}

func newMuxHolder() (*muxHolder, error) {
	m, err := newUDPMux()
	if err != nil {
		return nil, err
	}
	return &muxHolder{cur: m}, nil
}

func (h *muxHolder) get() *udpMux {
	h.mu.Lock()
	defer h.mu.Unlock()
	return h.cur
}

func (h *muxHolder) port() int { return h.get().port() }

func (h *muxHolder) punch(connID uint32, key []byte, cands []*net.UDPAddr, timeout time.Duration) (*udpLink, error) {
	return h.get().punch(connID, key, cands, timeout)
}

func (h *muxHolder) close() {
	h.mu.Lock()
	h.closed = true
	m := h.cur
	h.mu.Unlock()
	m.close()
}

func (h *muxHolder) isClosed() bool {
	h.mu.Lock()
	defer h.mu.Unlock()
	return h.closed
}

// rebind opens a new socket; the old one closes once no link or punch
// uses it, after 5 minutes at the latest.
func (h *muxHolder) rebind() (*udpMux, error) {
	fresh, err := newUDPMux()
	if err != nil {
		return nil, err
	}
	h.mu.Lock()
	if h.closed {
		h.mu.Unlock()
		fresh.close()
		return nil, net.ErrClosed
	}
	old := h.cur
	h.cur = fresh
	h.mu.Unlock()
	go h.retire(old)
	log.Printf("new UDP socket (port %d)", fresh.port())
	return fresh, nil
}

func (h *muxHolder) retire(old *udpMux) {
	for waited := time.Duration(0); waited < 5*time.Minute; waited += 15 * time.Second {
		if old.idle() || h.isClosed() {
			break
		}
		time.Sleep(15 * time.Second)
	}
	old.close()
}

// stunCheck asks the STUN servers; when none answers, once more on a new
// socket.
func (h *muxHolder) stunCheck(servers []string) (*net.UDPAddr, string) {
	pub, nat := h.get().stun.check(servers)
	if pub != nil || len(servers) == 0 || h.isClosed() {
		return pub, nat
	}
	log.Printf("STUN: no server answered: trying again on a new UDP socket")
	m, err := h.rebind()
	if err != nil {
		log.Printf("could not open a new UDP socket: %v", err)
		return pub, nat
	}
	return m.stun.check(servers)
}
