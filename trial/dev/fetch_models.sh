#!/bin/sh
# Downloads the models and the speech library at fixed versions and checks them.
set -eu
cd "$(dirname "$0")/.."
mkdir -p models libs
cd models

speech=https://github.com/k2-fsa/sherpa-onnx/releases/download
qwen=https://huggingface.co/litert-community/Qwen3.5-0.8B/resolve/9a09945f7292db1696aa49342cc0d2fe010363a1

fetch() { # url, sha256
	file=$(basename "$1")
	[ -f "$file.done" ] && return
	curl -fsSL -o "$file" "$1"
	echo "$2  $file" | sha256sum -c --quiet
	case "$file" in *.tar.bz2) tar -xjf "$file" && : > "$file" ;; esac
	touch "$file.done"
	echo "$file"
}

fetch "$qwen/Qwen3.5-0.8B_mixed48_h1024.litertlm" 61c65dbcaa86461184df1b60a82941c5d3e65fb535411d1b2192ccf222e98b35 &
fetch "$speech/asr-models/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8.tar.bz2" a2bc508667e1016024d4a335627c1f3d866a0b9e70a2279fed299b18e756e3d1 &
fetch "$speech/tts-models/sherpa-onnx-supertonic-3-tts-int8-2026-05-11.tar.bz2" 82fa96f91c4ef8abaae3a14a3f4153facf88bed821d1f7331cec2700f432c427 &
fetch "$speech/asr-models/silero_vad.int8.onnx" c36d490aff5ab924ca6c7aeec4d8f6bd3d22db6fa17611b9c5b17eae58ac3a20 &
fetch "$speech/v2.0.4/sherpa-onnx-static-link-onnxruntime-2.0.4.aar" 0a8a733aeec4da28f0a22375606ee1c7d8b9c7125babd707a9a0d4e3a3975087 &
wait

# In the layout that the app expects.
cd ..
ln -f models/sherpa-onnx-static-link-onnxruntime-2.0.4.aar libs/sherpa-onnx.aar
mkdir -p .cache/models/hearing .cache/models/speech .cache/models/thinking
ln -f models/Qwen3.5-0.8B_mixed48_h1024.litertlm .cache/models/thinking/qwen.litertlm
hearing=models/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8
ln -f models/silero_vad.int8.onnx $hearing/*.int8.onnx $hearing/tokens.txt .cache/models/hearing/
ln -f models/sherpa-onnx-supertonic-3-tts-int8-2026-05-11/* .cache/models/speech/
