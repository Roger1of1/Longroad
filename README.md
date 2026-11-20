# Transfer branch: the paid generation sources (not code)

The 156 files listed in `tools/widget-bake/generation/sources.sha256` on `claude/sleepy-meitner-fcf9up`: the paid AI clips
and images the drawn widget frames come from, the uploaded inputs, the mattes and the request records, 90 MB, as they lay in
the cloud session's scratch folder on 20 November 2026. Roger decided (evening of 19 November 2026, Seattle) that they are
kept on his T7 drive. This orphan branch only carries them to the Mac; it shares no history with the work branch and is
never merged. Once the Mac has copied them and `shasum -a 256 -c SHA256SUMS` passes there, the branch can be deleted.
