package match

import (
	"crypto/rand"
	"errors"
	"maps"
	"slices"
	"sync"

	"github.com/berkanyldrim/noobducky/server/internal/cosmetics"
	"github.com/berkanyldrim/noobducky/server/internal/duel"
	"github.com/berkanyldrim/noobducky/server/internal/league"
)

const maxRooms = 10_000

var (
	ErrNoRoom = errors.New("no such room")
	ErrBusy   = errors.New("player is already in a match")
	ErrCrowd  = errors.New("the server is full")
)

// Hub holds the open rooms.
// shortcut: rooms live in this process and end when it restarts, share them (e.g. Redis) before running a second server.
type Hub struct {
	record  Record
	botLook cosmetics.Loadout
	// Call reaches a player who is not watching, with the rival's name and the
	// room. It may block. Set it before the first room opens, or leave it nil.
	Call func(player, rival, room string, why Call)

	mu     sync.Mutex
	rooms  map[string]*Room
	player map[string]*Room // the room each player was last seated in
	queue  map[Mode][]*Room // opened by Seek and maybe still waiting, the oldest first
}

// Record saves a finished match and returns what it did for the players, the
// winner first. It may block, and is called again with the same match after an error.
type Record func(Ended) ([2]Outcome, error)

// Ended is a finished match. A bot has no id.
type Ended struct {
	ID            string // one of a kind, so that nothing counts twice
	Mode          Mode
	Winner, Loser string
	Forfeit       bool // the loser gave up
	Short         bool // and had hardly played: the winner did nothing for it
}

// Call is why a match needs a player who is not watching.
type Call string

const (
	Arrived  Call = "arrived"   // the friend is in the room
	YourTurn Call = "your_turn" // and the match is on
)

// Outcome is what a match did for one player.
type Outcome struct {
	Rank   league.Rank
	Earned int    // crumbs
	Unpaid Unpaid // why the match brought nothing, whatever the day's limit
}

// Unpaid says why a match counts for nothing. It keeps two accounts of one
// person from lifting each other.
type Unpaid string

const (
	Short Unpaid = "short" // the rival gave up at once
	Again Unpaid = "again" // these two have met too often today
)

func NewHub(record Record, botLook cosmetics.Loadout) *Hub {
	return &Hub{record: record, botLook: botLook, rooms: map[string]*Room{}, player: map[string]*Room{}, queue: map[Mode][]*Room{}}
}

// Open makes a room. With a bot level the match starts at once; otherwise it
// waits for a friend to join by code. ErrBusy comes with the current room.
func (h *Hub) Open(host Player, bot duel.Level) (*Room, error) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if old := h.busy(host.ID); old != nil {
		return old, ErrBusy
	}
	if bot == "" {
		return h.open(host, Friend)
	}
	r, err := h.open(host, Practice)
	if err == nil {
		err = r.Join(r.bot(bot))
	}
	return r, err
}

// Seek finds an online match: against whoever waits for one, or else in a new
// room that waits. Leagues are not compared.
// shortcut: a ranked player meets any league, limit the gap once enough people play at the same time.
func (h *Hub) Seek(p Player, m Mode) (*Room, error) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if old := h.busy(p.ID); old != nil {
		return old, ErrBusy
	}
	for _, r := range slices.Clone(h.queue[m]) {
		if !r.suits(p) {
			continue
		}
		h.unqueue(r) // taken now, or not waiting any more
		if r.Join(p) == nil {
			h.player[p.ID] = r
			return r, nil
		}
	}
	r, err := h.open(p, m)
	if err == nil {
		h.queue[m] = append(h.queue[m], r)
	}
	return r, err
}

// Leave takes a player out: a match that is on is lost.
func (h *Hub) Leave(code, id string) error {
	r, err := h.Room(code)
	if err != nil {
		return err
	}
	return r.leave(id)
}

// Free takes a player out of a room that waits. ErrBusy if a match is on.
func (h *Hub) Free(id string) error {
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.busy(id) != nil {
		return ErrBusy
	}
	return nil
}

// The methods below expect h.mu to be held.

// busy frees a player from a room that has not started, and returns the match
// that keeps them otherwise.
func (h *Hub) busy(id string) *Room {
	old := h.player[id]
	if old == nil {
		return nil
	}
	if !old.leaveIfIdle(id) {
		return old
	}
	return nil // the room stays a while when it is over: the rival may still report its chat
}

func (h *Hub) unqueue(r *Room) {
	h.queue[r.mode] = slices.DeleteFunc(h.queue[r.mode], func(q *Room) bool { return q == r })
}

func (h *Hub) open(host Player, m Mode) (*Room, error) {
	if len(h.rooms) >= maxRooms {
		return nil, ErrCrowd
	}
	code := newCode()
	for h.rooms[code] != nil {
		code = newCode()
	}
	r := newRoom(h, code, m, host)
	h.rooms[code], h.player[host.ID] = r, r
	return r, nil
}

// Join seats a friend by code, or brings a player back to their own match.
func (h *Hub) Join(code string, p Player) (*Room, error) {
	h.mu.Lock()
	defer h.mu.Unlock()
	r := h.rooms[code]
	if r == nil || r.mode != Friend && h.player[p.ID] != r {
		return nil, ErrNoRoom
	}
	if h.player[p.ID] != r {
		if old := h.busy(p.ID); old != nil {
			return old, ErrBusy
		}
	}
	if err := r.Join(p); err != nil {
		return nil, err
	}
	h.player[p.ID] = r
	return r, nil
}

func (h *Hub) Room(code string) (*Room, error) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if r := h.rooms[code]; r != nil {
		return r, nil
	}
	return nil, ErrNoRoom
}

// Live counts the matches that are on and the players who wait for a rival.
func (h *Hub) Live() (matches, waiting int) {
	h.mu.Lock()
	defer h.mu.Unlock()
	for _, r := range h.rooms {
		r.mu.Lock()
		switch r.phase {
		case Waiting:
			waiting++
		case Finished:
		default:
			matches++
		}
		r.mu.Unlock()
	}
	return matches, waiting
}

func (h *Hub) remove(r *Room) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.rooms[r.code] == r {
		delete(h.rooms, r.code)
	}
	h.unqueue(r)
	maps.DeleteFunc(h.player, func(_ string, in *Room) bool { return in == r }) // also a guest who left before the start
}

// leaveIfIdle takes a player out of a room that has not started, and reports
// whether they are free to go: a match that is on keeps them.
func (r *Room) leaveIfIdle(id string) bool {
	r.mu.Lock()
	defer r.mu.Unlock()
	seat := r.seat(id)
	if seat >= 0 && r.phase == Waiting {
		r.quit(seat)
		return true
	}
	return seat < 0 || r.phase == Finished
}

// newCode has no letters or digits that are easily mixed up.
func newCode() string {
	const abc = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
	b := make([]byte, 6)
	rand.Read(b)
	for i := range b {
		b[i] = abc[int(b[i])%len(abc)]
	}
	return string(b)
}
