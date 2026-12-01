//go:build updateserver

package main

import (
	"strings"
	"testing"
	"time"
)

// A store with versions 1.0.0 and 1.1.0 (from GitHub, no copies) and an
// importer that adds the release it is asked for.
func autoTest(t *testing.T) (*store, *autoImporter, *[]map[string]bool) {
	st, err := openStore(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	add := func(v string, local bool) {
		st.addFiles(v, "github", "", []versionFile{
			{Name: "Gundil_Intercom-" + v + "-android-arm64-v8a.apk", Package: "android-arm64-v8a", SHA256: strings.Repeat("a", 64), Local: local},
			{Name: "gundil-intercom-gateway-" + v + "-linux-arm64.tar.gz", Package: "gateway-linux-arm64", SHA256: strings.Repeat("b", 64), Local: local},
		})
	}
	add("1.0.0", false)
	add("1.1.0", false)
	job := &importJob{}
	a := newAutoImporter(st, "owner/repo", job)
	a.poll = 5 * time.Millisecond
	a.releases = func(string) ([]ghRelease, error) {
		return []ghRelease{{Tag: "v1.2.0"}, {Tag: "v1.1.0"}, {Tag: "v9.0.0", Prerelease: true}, {Tag: "v1.3.0-test.1"}}, nil
	}
	var keeps []map[string]bool
	a.importer = func(tag string, keep map[string]bool) error {
		keeps = append(keeps, keep)
		add(strings.TrimPrefix(tag, "v"), len(keep) > 0)
		return nil
	}
	return st, a, &keeps
}

func versionsOf(st *store) string {
	var v []string
	for _, e := range st.versionList() {
		v = append(v, e.Version)
	}
	return strings.Join(v, " ")
}

func TestAutoAddsNewestWithCopiesAndRemovesOlder(t *testing.T) {
	st, a, keeps := autoTest(t)
	st.setAutoSettings(autoSettings{Enabled: true, KeepCopies: true, KeepOnlyLatest: true})
	// A device pinned to 1.0.0 keeps that version.
	st.checkIn(device{ID: "phone-0001", Name: "Phone", Package: "android-arm64-v8a", Version: "1.0.0"})
	st.updateDevice("phone-0001", func(d *device) { d.Pin = "1.0.0" })

	// A failed copy of an earlier manual import is not this round's.
	a.job.set(func(j *importJob) { j.Error = "old: no space" })
	if err := a.once(); err != nil {
		t.Fatal(err)
	}
	if len(*keeps) != 1 || !(*keeps)[0]["android"] || !(*keeps)[0]["gateway"] {
		t.Fatalf("the newest stable release with every platform kept: %v", *keeps)
	}
	if got := versionsOf(st); got != "1.2.0 1.0.0" {
		t.Fatalf("versions: %s", got)
	}
	s := a.status()
	for _, want := range []string{"Added 1.2.0 with copies", "Removed 1.1.0", "Kept 1.0.0 (pinned: Phone)"} {
		if !strings.Contains(s.Result, want) {
			t.Errorf("result %q lacks %q", s.Result, want)
		}
	}

	// Nothing new: nothing added, nothing removed.
	if err := a.once(); err != nil || len(*keeps) != 1 || a.status().Result != "Kept 1.0.0 (pinned: Phone)." {
		t.Fatalf("second round: %v %d %q", err, len(*keeps), a.status().Result)
	}

	// The pin removed, a policy naming 1.0.0 still keeps it; then it goes.
	st.updateDevice("phone-0001", func(d *device) { d.Pin = "" })
	st.setPolicy(map[string]familyPolicy{"android": {Target: "1.0.0", Mode: "ask"}})
	a.once()
	if got := versionsOf(st); got != "1.2.0 1.0.0" {
		t.Fatalf("a policy's version must stay: %s", got)
	}
	st.setPolicy(map[string]familyPolicy{"android": {Target: "latest", Mode: "ask"}})
	a.once()
	if got := versionsOf(st); got != "1.2.0" {
		t.Fatalf("only the newest: %s", got)
	}
}

func TestAutoWithoutCopiesOrRemoving(t *testing.T) {
	st, a, keeps := autoTest(t)
	st.setAutoSettings(autoSettings{Enabled: true})
	if err := a.once(); err != nil {
		t.Fatal(err)
	}
	if len(*keeps) != 1 || len((*keeps)[0]) != 0 {
		t.Fatalf("added without copies: %v", *keeps)
	}
	if got := versionsOf(st); got != "1.2.0 1.1.0 1.0.0" {
		t.Fatalf("nothing removed: %s", got)
	}
	// Turning copies on later fetches them for the version already here.
	st.setAutoSettings(autoSettings{Enabled: true, KeepCopies: true})
	a.once()
	if len(*keeps) != 2 || !(*keeps)[1]["android"] {
		t.Fatalf("copies made later: %v", *keeps)
	}
}

// A failed copy (disk full) keeps the older versions.
func TestAutoKeepsOlderWhenACopyFails(t *testing.T) {
	st, a, _ := autoTest(t)
	st.setAutoSettings(autoSettings{Enabled: true, KeepCopies: true, KeepOnlyLatest: true})
	a.importer = func(tag string, keep map[string]bool) error {
		a.job.set(func(j *importJob) { j.Error = "no space left on device" })
		return nil
	}
	if err := a.once(); err == nil || !strings.Contains(err.Error(), "older versions kept") {
		t.Fatalf("got %v", err)
	}
	if got := versionsOf(st); got != "1.1.0 1.0.0" {
		t.Fatalf("nothing may be removed: %s", got)
	}
}

// The web API: settings saved, a round run, the status shown.
func TestAutoWeb(t *testing.T) {
	wt := newWebTest(t)
	wt.signIn()
	if code, _ := wt.do("POST", "/api/auto/run", nil); code != 409 {
		t.Fatalf("run while off: %d", code)
	}
	if code, _ := wt.do("POST", "/api/auto", map[string]any{"enabled": true, "keepCopies": true, "keepOnlyLatest": true}); code != 200 {
		t.Fatal("save")
	}
	_, out := wt.do("GET", "/api/auto", nil)
	s, _ := out["settings"].(map[string]any)
	if s["enabled"] != true || s["keepCopies"] != true || s["keepOnlyLatest"] != true {
		t.Fatalf("settings: %v", out)
	}
	st2, _ := openStore(wt.dir)
	if !st2.autoSettings().KeepOnlyLatest {
		t.Fatal("not saved to disk")
	}
}
