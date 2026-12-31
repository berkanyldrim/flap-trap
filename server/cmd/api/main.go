// Command api runs the game server.
//
//	ORDEK_DATABASE_URL  PostgreSQL (required); its schema is updated at the start
//	ORDEK_ADDR          listen address, default :8080
//	ORDEK_COSMETICS     catalog file, default ../config/cosmetics.json
//
// Without these the server runs, but lacks what they are for:
//
//	ORDEK_SMTP_ADDR     mail server, host:port, for sign-up and new passwords
//	ORDEK_SMTP_FROM     sender, "Flap Trap <no-reply@example.com>"
//	ORDEK_SMTP_USER, ORDEK_SMTP_PASSWORD
//	ORDEK_CONTACT       address for players, on the website (/gizlilik, /hesap-silme …)
//	ORDEK_ADMIN_PASSWORD, ORDEK_ADMIN_TOTP
//	                    the operator's panel on /admin/ (docs/DEPLOY.md), for the user
//	                    "admin": a password of 16 characters or more, and an authenticator app's key
//	ORDEK_REPORTS_TO    address that is told when a player reports a chat
//	ORDEK_GOOGLE_CLIENT_IDS, ORDEK_APPLE_CLIENT_IDS
//	                    apps whose sign-ins are taken, comma-separated
//	ORDEK_ADMOB_AD_UNITS
//	                    our rewarded ad units (Android and iPhone), comma-separated:
//	                    videos then pay when Google calls /admob/ssv
//	ORDEK_ADMOB_PUBLISHER_ID
//	                    pub-…, served in /app-ads.txt
//	ORDEK_GOOGLE_PLAY_PACKAGE, ORDEK_GOOGLE_PLAY_KEY
//	                    the Android app and, in base64, the JSON key of a service
//	                    account that may see its orders: Google Play then sells pearls
//	ORDEK_APPLE_BUNDLE_ID, ORDEK_APPLE_ISSUER_ID, ORDEK_APPLE_PURCHASE_KEY_ID, ORDEK_APPLE_PURCHASE_KEY
//	                    the same for the App Store: the iPhone app and an "In-App
//	                    Purchase" key (.p8, in base64)
//	ORDEK_ANDROID_CERTS SHA-256 fingerprints of the Android signing keys,
//	                    comma-separated: invite links then open the app
//	ORDEK_APPLE_APP_ID  TEAMID.bundle.id, the same for the iPhone
//	ORDEK_FCM_KEY       notices on Android: Firebase's service account file, in base64
//	ORDEK_APNS_KEY, ORDEK_APNS_KEY_ID
//	                    notices on the iPhone: Apple's .p8 file, in base64, and its
//	                    ID. Needs ORDEK_APPLE_APP_ID
package main

import (
	"cmp"
	"context"
	"encoding/base64"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"

	"github.com/berkanyldrim/noobducky/server/internal/admin"
	"github.com/berkanyldrim/noobducky/server/internal/admob"
	"github.com/berkanyldrim/noobducky/server/internal/api"
	"github.com/berkanyldrim/noobducky/server/internal/cosmetics"
	"github.com/berkanyldrim/noobducky/server/internal/mail"
	"github.com/berkanyldrim/noobducky/server/internal/match"
	"github.com/berkanyldrim/noobducky/server/internal/oidc"
	"github.com/berkanyldrim/noobducky/server/internal/purchase"
	"github.com/berkanyldrim/noobducky/server/internal/push"
	"github.com/berkanyldrim/noobducky/server/internal/store"
)

func main() {
	if err := run(); err != nil {
		slog.Error("server stopped", "err", err)
		os.Exit(1)
	}
}

func list(env string) []string {
	return strings.FieldsFunc(os.Getenv(env), func(c rune) bool { return c == ',' || c == ' ' })
}

// stores are the app stores that are set up. A wrong key stops the server: it
// would leave players without what they paid for.
func stores() (map[string]purchase.Store, error) {
	out := map[string]purchase.Store{}
	if pkg := os.Getenv("ORDEK_GOOGLE_PLAY_PACKAGE"); pkg != "" {
		key, err := base64.StdEncoding.DecodeString(os.Getenv("ORDEK_GOOGLE_PLAY_KEY"))
		if err != nil {
			return nil, fmt.Errorf("ORDEK_GOOGLE_PLAY_KEY: %w", err)
		}
		if out[purchase.Google], err = purchase.NewGoogle(pkg, key); err != nil {
			return nil, err
		}
	}
	if bundle := os.Getenv("ORDEK_APPLE_BUNDLE_ID"); bundle != "" {
		key, err := base64.StdEncoding.DecodeString(os.Getenv("ORDEK_APPLE_PURCHASE_KEY"))
		if err != nil {
			return nil, fmt.Errorf("ORDEK_APPLE_PURCHASE_KEY: %w", err)
		}
		if out[purchase.Apple], err = purchase.NewApple(bundle, os.Getenv("ORDEK_APPLE_ISSUER_ID"), os.Getenv("ORDEK_APPLE_PURCHASE_KEY_ID"), key); err != nil {
			return nil, err
		}
	}
	return out, nil
}

func config() (api.Config, error) {
	c := api.Config{Contact: os.Getenv("ORDEK_CONTACT"), Reports: os.Getenv("ORDEK_REPORTS_TO"), Providers: map[string]api.Verifier{}, Push: map[string]push.Sender{}, Links: api.Links(list("ORDEK_ANDROID_CERTS"), os.Getenv("ORDEK_APPLE_APP_ID"))}
	c.Ads = api.Ads{Verifier: admob.NewVerifier(admob.KeysURL), Units: list("ORDEK_ADMOB_AD_UNITS"), Publisher: os.Getenv("ORDEK_ADMOB_PUBLISHER_ID")}
	if addr := os.Getenv("ORDEK_SMTP_ADDR"); addr != "" {
		c.Mail = mail.SMTP{Addr: addr, From: cmp.Or(os.Getenv("ORDEK_SMTP_FROM"), "Flap Trap <no-reply@localhost>"),
			User: os.Getenv("ORDEK_SMTP_USER"), Password: os.Getenv("ORDEK_SMTP_PASSWORD")}
	} else {
		slog.Warn("no ORDEK_SMTP_ADDR: nobody can sign up by e-mail or reset a password")
	}
	if ids := list("ORDEK_GOOGLE_CLIENT_IDS"); len(ids) > 0 {
		c.Providers[oidc.Google] = oidc.NewGoogle(ids)
	}
	if ids := list("ORDEK_APPLE_CLIENT_IDS"); len(ids) > 0 {
		c.Providers[oidc.Apple] = oidc.NewApple(ids)
	}
	if raw := os.Getenv("ORDEK_FCM_KEY"); raw != "" {
		file, err := base64.StdEncoding.DecodeString(raw)
		if err != nil {
			return c, fmt.Errorf("ORDEK_FCM_KEY: %w", err)
		}
		if c.Push["android"], err = push.NewFCM(file); err != nil {
			return c, err
		}
	}
	if raw := os.Getenv("ORDEK_APNS_KEY"); raw != "" {
		file, err := base64.StdEncoding.DecodeString(raw)
		if err != nil {
			return c, fmt.Errorf("ORDEK_APNS_KEY: %w", err)
		}
		if c.Push["ios"], err = push.NewAPNs(file, os.Getenv("ORDEK_APNS_KEY_ID"), os.Getenv("ORDEK_APPLE_APP_ID")); err != nil {
			return c, err
		}
	}
	return c, nil
}

func run() error {
	raw, err := os.ReadFile(cmp.Or(os.Getenv("ORDEK_COSMETICS"), "../config/cosmetics.json"))
	if err != nil {
		return err
	}
	looks, err := cosmetics.Parse(raw)
	if err != nil {
		return err
	}
	url := os.Getenv("ORDEK_DATABASE_URL")
	if url == "" {
		return errors.New("ORDEK_DATABASE_URL is not set")
	}
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	players, err := store.Open(ctx, url)
	if err != nil {
		return err
	}
	defer players.Close()
	players.Earn = looks.Earn
	c, err := config()
	if err != nil {
		return err
	}
	botLook, err := looks.Dress(cosmetics.Loadout{"color": "brown", "hat": "straw", "neck": "scarf_red"}, nil)
	if err != nil {
		return err
	}
	if c.Stores, err = stores(); err != nil {
		return err
	}
	hub := match.NewHub(players.Record, botLook)
	if password, key := os.Getenv("ORDEK_ADMIN_PASSWORD"), os.Getenv("ORDEK_ADMIN_TOTP"); password != "" || key != "" {
		// A mistake here closes the panel, not the game.
		if panel, err := admin.New(hub, players, looks, password, key); err != nil {
			slog.Error("no admin panel", "err", err)
		} else {
			c.Admin = panel
		}
	}
	go purchase.TakeBack(ctx, c.Stores, players)
	srv := &http.Server{
		Addr:              cmp.Or(os.Getenv("ORDEK_ADDR"), ":8080"),
		Handler:           api.New(hub, looks, players, c),
		ReadHeaderTimeout: 5 * time.Second,
		// Nobody may hold a connection by sending or reading slowly; a stream sets its own limits.
		ReadTimeout:    10 * time.Second,
		WriteTimeout:   30 * time.Second,
		IdleTimeout:    2 * time.Minute,
		MaxHeaderBytes: 16 << 10,
	}
	go func() {
		<-ctx.Done()
		srv.Close() // open streams never finish by themselves, so don't wait for them
	}()
	slog.Info("listening", "addr", srv.Addr)
	if err := srv.ListenAndServe(); !errors.Is(err, http.ErrServerClosed) {
		return err
	}
	return nil
}
