package stream

import (
	"context"
	"errors"
	"testing"
	"time"
)

func TestParseAvailableAt(t *testing.T) {
	stdout := `{"id":"a","available_at":100}
{"id":"b","requested_formats":[{"available_at":50},{"available_at":75}]}
{"id":"c"}
not json
{"id":"p","entries":[{"id":"d","available_at":200.0}]}`

	got := parseAvailableAt(stdout)
	want := map[string]int64{"a": 100, "b": 75, "d": 200}
	if len(got) != len(want) {
		t.Fatalf("parseAvailableAt() = %v, want %v", got, want)
	}
	for id, at := range want {
		if got[id] != at {
			t.Errorf("parseAvailableAt()[%q] = %d, want %d", id, got[id], at)
		}
	}
}

func TestWaitAvailable(t *testing.T) {
	ctx := context.Background()

	start := time.Now()
	if err := WaitAvailable(ctx, 0); err != nil {
		t.Fatalf("WaitAvailable(0) = %v", err)
	}
	if err := WaitAvailable(ctx, time.Now().Add(-time.Minute).Unix()); err != nil {
		t.Fatalf("WaitAvailable(past) = %v", err)
	}
	if d := time.Since(start); d > 100*time.Millisecond {
		t.Fatalf("WaitAvailable without future deadline took %s", d)
	}

	start = time.Now()
	if err := WaitAvailable(ctx, time.Now().Add(2*time.Second).Unix()); err != nil {
		t.Fatalf("WaitAvailable(future) = %v", err)
	}
	if d := time.Since(start); d < 500*time.Millisecond {
		t.Fatalf("WaitAvailable(future) returned after %s, want a wait", d)
	}

	cctx, cancel := context.WithCancel(ctx)
	cancel()
	if err := WaitAvailable(cctx, time.Now().Add(time.Minute).Unix()); !errors.Is(err, context.Canceled) {
		t.Fatalf("WaitAvailable(canceled) = %v, want context.Canceled", err)
	}
}

func TestPickMediaURLAvailableAt(t *testing.T) {
	info := &YTDLPInfo{Url: "https://rr1---sn-x.googlevideo.com/videoplayback?itag=251", AvailableAt: 123}
	if mu := PickMediaURL(info); mu.AvailableAt != 123 {
		t.Fatalf("PickMediaURL().AvailableAt = %d, want 123 (url=%q)", mu.AvailableAt, mu.URL)
	}
	if mu := PickMediaURL(&YTDLPInfo{AvailableAt: 123}); mu.AvailableAt != 0 {
		t.Fatalf("PickMediaURL(no url).AvailableAt = %d, want 0", mu.AvailableAt)
	}
}
