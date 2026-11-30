//go:build updateserver

package main

// Automatic versions (Versions tab → Automatic): the newest GitHub release
// is added by itself, with copies of every platform's files kept on this
// server, and older versions are removed with their files. A version a
// device is pinned to, or that a policy names, is kept: removing it would
// leave those devices with nothing to install.

import (
	"errors"
	"fmt"
	"log"
	"sort"
	"strings"
	"sync"
	"time"
)

// autoSettings: saved in auto.json.
type autoSettings struct {
	Enabled        bool `json:"enabled"`        // Add each new release from GitHub.
	KeepCopies     bool `json:"keepCopies"`     // Keep every platform's files here.
	KeepOnlyLatest bool `json:"keepOnlyLatest"` // Remove older versions and their files.
}

func (s *store) autoSettings() autoSettings {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.auto
}

func (s *store) setAutoSettings(a autoSettings) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.auto = a
	return writeJSON(s.path("auto.json"), a)
}

// protectedVersions: versions that devices are pinned to or a policy names,
// with why ("pinned: Phone").
func (s *store) protectedVersions() map[string]string {
	s.mu.Lock()
	defer s.mu.Unlock()
	out := map[string]string{}
	for _, p := range s.policy {
		if p.Target != "" && p.Target != "latest" {
			out[p.Target] = "named in the policy"
		}
	}
	for _, d := range s.devices {
		if d.Pin != "" {
			if _, ok := out[d.Pin]; !ok {
				out[d.Pin] = "pinned: " + d.Name
			}
		}
	}
	return out
}

type autoStatus struct {
	LastCheck time.Time `json:"lastCheck"`
	Result    string    `json:"result"`
	Busy      bool      `json:"busy"`
}

type autoImporter struct {
	st   *store
	repo string
	job  *importJob

	kick chan struct{}
	run1 sync.Mutex // One round at a time.
	mu   sync.Mutex
	stat autoStatus

	// Replaced in tests.
	releases func(repo string) ([]ghRelease, error)
	importer func(tag string, keep map[string]bool) error
	poll     time.Duration
}

func newAutoImporter(st *store, repo string, job *importJob) *autoImporter {
	a := &autoImporter{st: st, repo: repo, job: job, kick: make(chan struct{}, 1),
		releases: githubReleases, poll: 2 * time.Second}
	a.importer = func(tag string, keep map[string]bool) error {
		return importRelease(st, repo, tag, keep, job)
	}
	return a
}

func (a *autoImporter) status() autoStatus {
	a.mu.Lock()
	defer a.mu.Unlock()
	return a.stat
}

func (a *autoImporter) set(f func(s *autoStatus)) {
	a.mu.Lock()
	f(&a.stat)
	a.mu.Unlock()
}

// Kick asks for a round now (after a settings change or Check now).
func (a *autoImporter) Kick() {
	select {
	case a.kick <- struct{}{}:
	default:
	}
}

// run: a round a minute after start, then every 6 hours or when kicked.
func (a *autoImporter) run() {
	timer := time.NewTimer(time.Minute)
	for {
		select {
		case <-timer.C:
		case <-a.kick:
			timer.Stop()
		}
		if a.st.autoSettings().Enabled {
			if err := a.once(); err != nil {
				log.Printf("automatic versions: %v", err)
			}
		}
		timer.Reset(6 * time.Hour)
	}
}

// once: adds the newest release if it isn't here (with copies when asked),
// then removes the older versions when asked.
func (a *autoImporter) once() (err error) {
	a.run1.Lock()
	defer a.run1.Unlock()
	cfg := a.st.autoSettings()
	a.set(func(s *autoStatus) { s.Busy = true })
	var did []string
	defer func() {
		a.set(func(s *autoStatus) {
			s.Busy, s.LastCheck = false, time.Now()
			switch {
			case err != nil:
				s.Result = err.Error()
			case len(did) == 0:
				s.Result = "Up to date."
			default:
				s.Result = strings.Join(did, " ")
			}
		})
	}()

	rels, err := a.releases(a.repo)
	if err != nil {
		return fmt.Errorf("could not read the releases from GitHub: %v", err)
	}
	var newest *ghRelease
	for i := range rels {
		r := &rels[i]
		if r.Draft || r.Prerelease || !validVersion(r.Tag) {
			continue
		}
		if newest == nil || compareVersions(r.Tag, newest.Tag) > 0 {
			newest = r
		}
	}
	if newest == nil {
		return errors.New("no release with app files on GitHub")
	}
	latest := strings.TrimPrefix(newest.Tag, "v")

	keep := map[string]bool{}
	if cfg.KeepCopies {
		for _, f := range families {
			keep[f.ID] = true
		}
	}
	have := a.st.findVersionCopy(latest)
	if have == nil || (cfg.KeepCopies && !allLocal(have)) {
		if err := a.waitJob(); err != nil {
			return err
		}
		// An error left from an earlier (manual) import isn't this one's.
		a.job.set(func(j *importJob) { j.Error = "" })
		if err := a.importer(newest.Tag, keep); err != nil {
			return fmt.Errorf("adding %s: %v", latest, err)
		}
		if err := a.waitJob(); err != nil {
			return err
		}
		if j := a.job.snapshot(); j["error"] != "" && j["error"] != nil {
			// Some copies failed (disk full?): keep the old versions.
			return fmt.Errorf("added %s, but a copy failed (%v); older versions kept", latest, j["error"])
		}
		what := "Added " + latest
		if cfg.KeepCopies {
			what += " with copies of every platform's files"
		}
		did = append(did, what+".")
		log.Printf("automatic versions: %s", strings.TrimSuffix(what, "."))
	}

	if cfg.KeepOnlyLatest {
		prot := a.st.protectedVersions()
		var removed, kept []string
		for _, e := range a.st.versionList() {
			if compareVersions(e.Version, latest) == 0 {
				continue
			}
			if why, ok := prot[e.Version]; ok {
				kept = append(kept, fmt.Sprintf("%s (%s)", e.Version, why))
				continue
			}
			if err := a.st.deleteVersion(e.Version); err == nil {
				removed = append(removed, e.Version)
			}
		}
		sort.Strings(kept)
		if len(removed) > 0 {
			did = append(did, "Removed "+strings.Join(removed, ", ")+" and their files.")
			log.Printf("automatic versions: removed %s", strings.Join(removed, ", "))
		}
		if len(kept) > 0 {
			did = append(did, "Kept "+strings.Join(kept, ", ")+".")
		}
	}
	return nil
}

// waitJob: until no copies are downloading (up to 6 hours).
func (a *autoImporter) waitJob() error {
	end := time.Now().Add(6 * time.Hour)
	for a.job.snapshot()["running"] == true {
		if time.Now().After(end) {
			return errors.New("copies are still downloading after 6 hours")
		}
		time.Sleep(a.poll)
	}
	return nil
}

func (s *store) findVersionCopy(v string) *versionEntry {
	for _, e := range s.versionList() {
		if compareVersions(e.Version, v) == 0 {
			c := e
			return &c
		}
	}
	return nil
}

func allLocal(e *versionEntry) bool {
	for _, f := range e.Files {
		if !f.Local {
			return false
		}
	}
	return true
}
