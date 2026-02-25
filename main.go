package main

import (
	"bytes"
	"flag"
	"log"
	"net/http"
	"os"
	"os/signal"
	"strconv"
	"syscall"
	"time"

	"github.com/fsnotify/fsnotify"
	_ "net/http/pprof"
)

func main() {
	log.Printf("starting watcher...")
	// handle command line arguments
	watchedPath := flag.String("watched", "", "full path to the file to watch")
	contentPath := flag.String("content", "", "full path to file with expected content")
	everySpec := flag.String("every", "5m", "how often to rewrite periodically (e.g. 5m, 1h)")
	modeSpec := flag.String("mode", "0644", "watched file mode (e.g. 0644)")
	pprofAddr := flag.String("pprof", "", "pprof listen address (disabled when empty, e.g. 127.0.0.1:6060)")
	flag.Parse()

	if *pprofAddr != "" {
		go func() {
			log.Printf("pprof enabled on http://%s/debug/pprof/", *pprofAddr)
			if err := http.ListenAndServe(*pprofAddr, nil); err != nil {
				log.Printf("pprof server stopped: %v", err)
			}
		}()
	}

	interval, err := time.ParseDuration(*everySpec)
	if err != nil {
		log.Fatalf("invalid duration format: %v", err)
	}
	parsedMode, err := strconv.ParseUint(*modeSpec, 8, 32)
	if err != nil {
		log.Fatalf("invalid file mode: %v", err)
	}
	fileMode := os.FileMode(parsedMode)

	// setup file watcher
	watcher, err := fsnotify.NewWatcher()
	if err != nil {
		log.Fatal(err)
	}
	defer watcher.Close()
	if err := watcher.Add(*watchedPath); err != nil {
		log.Printf("warning: could not watch %s: %v", *watchedPath, err)
	}

	syncFile := func() {
		desiredContent, err := os.ReadFile(*contentPath)
		if err != nil {
			log.Printf("error reading source: %v", err)
			return
		}
		currentInfo, err := os.Stat(*watchedPath)
		if err == nil {
			currentContent, _ := os.ReadFile(*watchedPath)
			if currentInfo.Mode().Perm() == fileMode && bytes.Equal(currentContent, desiredContent) {
				log.Printf("no changes detected in file %s.", *watchedPath)
				return // no changes detected, skip write
			}
		}

		// remove watcher temporarily to avoid triggering on our own write, write the file, then re-add the watcher
		if watcher != nil {
			if err = watcher.Remove(*watchedPath); err != nil {
				// log.Printf("warning: could not remove watch on %s: %v", *watchedPath, err)
			}
		} else {
			log.Printf("error: watcher not initialized.")
		}
		err = os.WriteFile(*watchedPath, desiredContent, fileMode)
		if err != nil {
			log.Printf("error writing: %v", err)
		} else {
			log.Printf("file %s updated successfully with the content from %s.", *watchedPath, *contentPath)
		}
		if watcher != nil {
			if err = watcher.Add(*watchedPath); err != nil {
				log.Printf("warning: could not re-add watch on %s: %v", *watchedPath, err)
			}
		} else {
			log.Printf("error: watcher not initialized.")
		}
	}

	// initial sync before watching
	log.Printf("watching %s. periodic sync every %v.", *watchedPath, interval)
	syncFile()

	// setup periodic sync ticker
	ticker := time.NewTicker(interval)
	defer ticker.Stop()

	// handle graceful shutdown
	sigCh := make(chan os.Signal, 1)
	signal.Notify(sigCh, syscall.SIGTERM, syscall.SIGINT)
	defer signal.Stop(sigCh)

	var lastSync time.Time

	// main event loop
	for {
		select {
		case sig := <-sigCh:
			log.Printf("received signal %s, shutting down.", sig)
			return
		case event, ok := <-watcher.Events:
			if !ok {
				return
			}
			// ignore events if they happened too close to our own sync
			if time.Since(lastSync) < 100*time.Millisecond {
				continue
			}
			// sync on write or if the file is replaced/removed
			if event.Op&(fsnotify.Write|fsnotify.Remove|fsnotify.Rename) != 0 {
				log.Printf("change detected: %v", event.Op)
				syncFile()
				lastSync = time.Now()
				// re-add watch if the file was deleted/renamed
				if event.Op&(fsnotify.Remove|fsnotify.Rename) != 0 {
					watcher.Add(*watchedPath)
				}
			}
		case <-ticker.C:
			syncFile()
			lastSync = time.Now()
		case err, ok := <-watcher.Errors:
			if !ok {
				return
			}
			log.Println("watcher error:", err)
		}
	}
}
