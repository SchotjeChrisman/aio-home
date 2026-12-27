#!/bin/sh
# Downloads the models and the speech library at fixed versions, checks them and
# puts them where the app's build expects them.
set -eu
cd "$(dirname "$0")/.."

sherpa=https://github.com/k2-fsa/sherpa-onnx/releases/download
voice=sherpa-onnx-supertonic-3-tts-int8-2026-05-11
# From Hugging Face, because the archive with the same name on GitHub gets replaced.
hearing=https://huggingface.co/csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8/resolve/47ae16ffe8296c615b38407145d645adf5f9e8c0
thinking=https://huggingface.co/litert-community/Qwen3.5-0.8B/resolve/9a09945f7292db1696aa49342cc0d2fe010363a1

# Usage: fetch FILE SHA256 URL. A file only gets its name once it is checked.
fetch() {
	[ -f "$1" ] && return
	curl -fsSL -o "$1.part" "$3"
	echo "$2  $1.part" | sha256sum -c --quiet
	mv "$1.part" "$1"
	echo "$1"
}

mkdir -p libs models .cache/models/hearing .cache/models/speech .cache/models/thinking
downloads=
start() {
	fetch "$@" &
	downloads="$downloads $!"
}
start libs/sherpa-onnx.aar 0a8a733aeec4da28f0a22375606ee1c7d8b9c7125babd707a9a0d4e3a3975087 "$sherpa/v2.0.4/sherpa-onnx-static-link-onnxruntime-2.0.4.aar"
start models/$voice.tar.bz2 82fa96f91c4ef8abaae3a14a3f4153facf88bed821d1f7331cec2700f432c427 "$sherpa/tts-models/$voice.tar.bz2"
cd .cache/models
start hearing/silero_vad.int8.onnx c36d490aff5ab924ca6c7aeec4d8f6bd3d22db6fa17611b9c5b17eae58ac3a20 "$sherpa/asr-models/silero_vad.int8.onnx"
start hearing/encoder.int8.onnx 269c3819b33395c9a85b68afa6378d76cb52ccb2f38cb9e657285c23e0a1ebe8 "$hearing/encoder.int8.onnx"
start hearing/decoder.int8.onnx 0222a86147299d4dee90edf95b6d13827edb42ad8b7c9cf0b2582f030937c0b5 "$hearing/decoder.int8.onnx"
start hearing/joiner.int8.onnx cbd02f3696e9944970111fb439d9c3fd365a80374565f13f2b9c7007d253fc98 "$hearing/joiner.int8.onnx"
start hearing/tokens.txt d58544679ea4bc6ac563d1f545eb7d474bd6cfa467f0a6e2c1dc1c7d37e3c35d "$hearing/tokens.txt"
start thinking/qwen.litertlm 61c65dbcaa86461184df1b60a82941c5d3e65fb535411d1b2192ccf222e98b35 "$thinking/Qwen3.5-0.8B_mixed48_h1024.litertlm"
cd ../..

# One by one, because a plain wait forgets which of them failed.
for download in $downloads; do wait "$download"; done
tar -xjf models/$voice.tar.bz2 -C .cache/models/speech --strip-components=1
