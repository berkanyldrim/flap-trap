package api

import (
	"bytes"
	"embed"
	"html/template"
	"net/http"
)

//go:embed pages site
var pageFiles embed.FS

// stores are the buttons on the front page. A link works only once the game is
// out there: until Live is true the button says that it is coming.
var stores = []struct {
	Name, URL string
	Live      bool
}{
	{"App Store", "https://apps.apple.com/app/id6854757080", false},
	{"Google Play", "https://play.google.com/store/apps/details?id=com.berkanyldrim.noobducky", false},
}

// A sitePage is one page in one language. Path is its address, Other the same
// page in the other language, Contact the address to write to.
type sitePage struct {
	Path, Other, Contact string
	En, Home             bool
	Stores               any
}

// pages are the website: what the stores and players need to read, by path.
func pages(contact string) map[string][]byte {
	out := map[string][]byte{}
	for _, p := range []struct{ tr, en, trFile, enFile string }{
		{"/", "/en", "home", "home"},
		{"/destek", "/en/support", "destek", "support"},
		{"/gizlilik", "/en/privacy", "gizlilik", "privacy"},
		{"/sartlar", "/en/terms", "sartlar", "terms"},
		{"/hesap-silme", "/en/delete-account", "hesap-silme", "delete-account"},
	} {
		add := func(path, other, file string, en bool) {
			var b bytes.Buffer
			if err := template.Must(template.ParseFS(pageFiles, "pages/layout.html", "pages/"+file+".html")).Execute(&b, sitePage{path, other, contact, en, file == "home", stores}); err != nil {
				panic(err) // at the start
			}
			if path == "/" {
				path = "/{$}"
			}
			out[path] = b.Bytes()
		}
		add(p.tr, p.en, p.trFile, false)
		add(p.en, p.tr, p.enFile, true)
	}
	return out
}

func page(body []byte) http.HandlerFunc {
	return func(w http.ResponseWriter, _ *http.Request) {
		h := w.Header()
		h.Set("Content-Type", "text/html; charset=utf-8")
		h.Set("Content-Security-Policy", "default-src 'none'; img-src 'self'; font-src 'self'; style-src 'self' 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'")
		h.Set("X-Content-Type-Options", "nosniff")
		w.Write(body)
	}
}

// siteFile sends the website's pictures, fonts and styles.
func siteFile(w http.ResponseWriter, r *http.Request) {
	h := w.Header()
	h.Set("Cache-Control", "public, max-age=3600")
	h.Set("X-Content-Type-Options", "nosniff")
	http.ServeFileFS(w, r, pageFiles, "site/"+r.PathValue("file"))
}
