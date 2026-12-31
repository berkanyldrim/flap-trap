package purchase

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strconv"
	"time"

	"golang.org/x/oauth2/google"
)

// refundsKept is how far back Google lists refunds: 30 days, and a request for
// exactly that much is refused because it arrives a moment later.
const refundsKept = 29 * 24 * time.Hour

type googlePlay struct {
	base   string // of the app in the Play Developer API
	client *http.Client
}

// NewGoogle asks the Play Developer API about the app pkg. key is the JSON key
// of a service account that the Play Console lets see orders.
func NewGoogle(pkg string, key []byte) (Store, error) {
	c, err := google.JWTConfigFromJSON(key, "https://www.googleapis.com/auth/androidpublisher")
	if err != nil {
		return nil, fmt.Errorf("purchase: google key: %w", err)
	}
	client := c.Client(context.Background())
	client.Timeout = 8 * time.Second // the app waits 10
	return &googlePlay{"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/" + url.PathEscape(pkg), client}, nil
}

func (g *googlePlay) Check(ctx context.Context, product, token string) (Purchase, error) {
	var p struct {
		OrderID string `json:"orderId"`
		State   *int   `json:"purchaseState"` // 0 paid, 1 cancelled, 2 pending
		Account string `json:"obfuscatedExternalAccountId"`
	}
	status, err := getJSON(ctx, g.client, g.base+"/purchases/products/"+url.PathEscape(product)+"/tokens/"+url.PathEscape(token), "", &p)
	switch {
	case status == 400 || status == 404 || status == 410:
		return Purchase{}, ErrInvalid
	case err != nil:
		return Purchase{}, err
	case p.State == nil || *p.State != 0 || p.OrderID == "":
		return Purchase{}, ErrInvalid
	}
	return Purchase{p.OrderID, p.Account}, nil
}

func (g *googlePlay) Refunded(ctx context.Context, _ []string) (ids []string, err error) {
	q := url.Values{"startTime": {strconv.FormatInt(time.Now().Add(-refundsKept).UnixMilli(), 10)}}
	for {
		var page struct {
			Voided []struct {
				OrderID string `json:"orderId"`
			} `json:"voidedPurchases"`
			Next struct {
				Token string `json:"nextPageToken"`
			} `json:"tokenPagination"`
		}
		if _, err := getJSON(ctx, g.client, g.base+"/purchases/voidedpurchases?"+q.Encode(), "", &page); err != nil {
			return ids, err
		}
		for _, v := range page.Voided {
			ids = append(ids, v.OrderID)
		}
		if page.Next.Token == "" {
			return ids, nil
		}
		q.Set("token", page.Next.Token)
	}
}

// getJSON reads an answer into v. Any status but 200 is an error too.
func getJSON(ctx context.Context, c *http.Client, url, bearer string, v any) (status int, err error) {
	req, err := http.NewRequestWithContext(ctx, "GET", url, nil)
	if err != nil {
		return 0, err
	}
	if bearer != "" {
		req.Header.Set("Authorization", "Bearer "+bearer)
	}
	res, err := c.Do(req)
	if err != nil {
		return 0, fmt.Errorf("purchase: %w", err)
	}
	defer res.Body.Close()
	if res.StatusCode != 200 {
		why, _ := io.ReadAll(io.LimitReader(res.Body, 300))
		return res.StatusCode, fmt.Errorf("purchase: %s answered %s: %s", req.URL.Host, res.Status, why)
	}
	if err := json.NewDecoder(io.LimitReader(res.Body, 4<<20)).Decode(v); err != nil {
		return 0, fmt.Errorf("purchase: %s: %w", req.URL.Host, err)
	}
	return 200, nil
}
