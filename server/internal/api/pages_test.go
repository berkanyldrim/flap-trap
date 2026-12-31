package api

import (
	"io"
	"net/http"
	"regexp"
	"strings"
	"testing"
)

func TestPages(t *testing.T) {
	srv, _ := serve(t, Config{Contact: "help@example.com"})
	for path, want := range map[string]string{"/": "Yakında", "/en": "Coming soon", "/destek": "mailto:help@example.com", "/gizlilik": "AdMob", "/sartlar": "Sohbet", "/hesap-silme": "help@example.com?subject",
		"/en/support": "mailto:help@example.com", "/en/privacy": "AdMob", "/en/terms": "Chat", "/en/delete-account": "help@example.com?subject"} {
		res, err := http.Get(srv.URL + path)
		if err != nil {
			t.Fatal(err)
		}
		body, _ := io.ReadAll(res.Body)
		res.Body.Close()
		if res.StatusCode != 200 || !strings.Contains(string(body), want) || !strings.HasSuffix(strings.TrimSpace(string(body)), "</html>") {
			t.Errorf("%s = %d %s", path, res.StatusCode, body)
		}
		// The switch at the top leads to the same page in the other language.
		if other := regexp.MustCompile(`class="lang">.*?<a href="([^"]+)"`).FindSubmatch(body); other == nil {
			t.Errorf("%s has no language switch", path)
		} else if res, err := http.Get(srv.URL + string(other[1])); err != nil || res.StatusCode != 200 || strings.HasPrefix(path, "/en") == strings.HasPrefix(string(other[1]), "/en") {
			t.Errorf("%s switches to %s", path, other[1])
		} else {
			res.Body.Close()
		}
	}
	res, err := http.Get(srv.URL + "/")
	if err != nil {
		t.Fatal(err)
	}
	home, _ := io.ReadAll(res.Body)
	res.Body.Close()
	css, _ := pageFiles.ReadFile("site/site.css")
	files := regexp.MustCompile(`/site/([\w.]+\.\w+)|url\(([\w.]+)\)`).FindAllStringSubmatch(string(home)+string(css), -1)
	if len(files) < 12 {
		t.Errorf("only %d files on the front page", len(files))
	}
	for _, f := range files {
		if res, err := http.Get(srv.URL + "/site/" + f[1] + f[2]); err != nil || res.StatusCode != 200 {
			t.Errorf("%s: %v %v", f[0], res, err)
		}
	}
	if res, err := http.Get(srv.URL + "/yok"); err != nil || res.StatusCode != 404 {
		t.Errorf("unknown page: %v %v", res, err)
	}
	srv, _ = serve(t, Config{})
	if res, err := http.Get(srv.URL + "/gizlilik"); err != nil || res.StatusCode != 404 {
		t.Errorf("without an address: %v %v", res, err)
	}
}
