# ==============================================================================
# YouTube

# Save a YouTube video's audio as a 128 kbps mp3 in ~/Downloads, named after the
# video title. The real script lives in ~/.local/bin so the Chrome extension can use it too.
download_yt_mp3() {
  ~/.local/bin/download_yt_mp3 "$@"
}
