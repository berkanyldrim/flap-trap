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

// pages are the website: what the stores and players need to read, by path.
// contact is the address on them.
func pages(contact string) map[string][]byte {
	out := map[string][]byte{}
	add := func(path string, data any, files ...string) {
		for i, f := range files {
			files[i] = "pages/" + f + ".html"
		}
		var b bytes.Buffer
		if err := template.Must(template.ParseFS(pageFiles, files...)).Execute(&b, data); err != nil {
			panic(err) // at the start
		}
		out[path] = b.Bytes()
	}
	add("/{$}", map[string]any{"Stores": stores, "En": false}, "home")
	add("/en", map[string]any{"Stores": stores, "En": true}, "home")
	for _, name := range []string{"destek", "gizlilik", "sartlar", "hesap-silme"} {
		add("/"+name, contact, "layout", name)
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

// siteFile sends the front page's pictures and fonts.
func siteFile(w http.ResponseWriter, r *http.Request) {
	h := w.Header()
	h.Set("Cache-Control", "public, max-age=3600")
	h.Set("X-Content-Type-Options", "nosniff")
	http.ServeFileFS(w, r, pageFiles, "site/"+r.PathValue("file"))
}
