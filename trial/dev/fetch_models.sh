#!/bin/sh
# Downloads the models and the speech library at fixed versions, checks them and
# puts them where the app's build expects them.
set -eu
cd "$(dirname "$0")/.."

sherpa=https://github.com/k2-fsa/sherpa-onnx/releases/download
# From Hugging Face, because the archive with the same name on GitHub gets replaced.
hearing=https://huggingface.co/csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8/resolve/47ae16ffe8296c615b38407145d645adf5f9e8c0
words=https://huggingface.co/onnx-community/chatterbox-multilingual-ONNX/resolve/452d3f434aa592098f1eedac9099f33642ab2da5/onnx
# The one of Turbo needs one round where the multilingual one needs ten, and knows the same sounds.
sound=https://huggingface.co/ResembleAI/chatterbox-turbo-ONNX/resolve/d21799bd0354adb85e348b8a0442a8405110a2cf/onnx
thinking=https://huggingface.co/litert-community/Qwen3.5-0.8B/resolve/9a09945f7292db1696aa49342cc0d2fe010363a1

# Usage: fetch FILE SHA256 URL. A file only gets its name once it is checked.
fetch() {
	[ -f "$1" ] && return
	curl -fsSL -o "$1.part" "$3"
	echo "$2  $1.part" | sha256sum -c --quiet
	mv "$1.part" "$1"
	echo "$1"
}

mkdir -p libs .cache/models/hearing .cache/models/speech .cache/models/thinking
downloads=
start() {
	fetch "$@" &
	downloads="$downloads $!"
}
start libs/sherpa-onnx.aar 0a8a733aeec4da28f0a22375606ee1c7d8b9c7125babd707a9a0d4e3a3975087 "$sherpa/v2.0.4/sherpa-onnx-static-link-onnxruntime-2.0.4.aar"
cd .cache/models
start hearing/silero_vad.int8.onnx c36d490aff5ab924ca6c7aeec4d8f6bd3d22db6fa17611b9c5b17eae58ac3a20 "$sherpa/asr-models/silero_vad.int8.onnx"
start hearing/encoder.int8.onnx 269c3819b33395c9a85b68afa6378d76cb52ccb2f38cb9e657285c23e0a1ebe8 "$hearing/encoder.int8.onnx"
start hearing/decoder.int8.onnx 0222a86147299d4dee90edf95b6d13827edb42ad8b7c9cf0b2582f030937c0b5 "$hearing/decoder.int8.onnx"
start hearing/joiner.int8.onnx cbd02f3696e9944970111fb439d9c3fd365a80374565f13f2b9c7007d253fc98 "$hearing/joiner.int8.onnx"
start hearing/tokens.txt d58544679ea4bc6ac563d1f545eb7d474bd6cfa467f0a6e2c1dc1c7d37e3c35d "$hearing/tokens.txt"
start thinking/qwen.litertlm 61c65dbcaa86461184df1b60a82941c5d3e65fb535411d1b2192ccf222e98b35 "$thinking/Qwen3.5-0.8B_mixed48_h1024.litertlm"
start speech/embed_tokens.onnx f785819ca4f6271262d5bb8971d62796c3a909e3b031982c113dbe83a4c3b854 "$words/embed_tokens.onnx"
start speech/embed_tokens.onnx_data 2a15f7dd73b2ee47f6edf87740324011594b5a528ed6471ae55e327ed6cad68c "$words/embed_tokens.onnx_data"
start speech/language_model_q4.onnx 7f8cdca83b2493536cbf3acf421199808a3d68736f55f4eabd20ef8a99da4313 "$words/language_model_q4.onnx"
start speech/language_model_q4.onnx_data e79ab8784122a501718868b9631ff46e151c552d9b24e50f25d721f375e3526c "$words/language_model_q4.onnx_data"
start speech/conditional_decoder_q4.onnx dccb7a6cea3472dc7f7d070eeb70ade18e6327fb4ec61a3d62cf211bfed90ea2 "$sound/conditional_decoder_q4.onnx"
start speech/conditional_decoder_q4.onnx_data b5c5317e0b79a1a19dd3d5e2b2091ea06b15716716ab801a54eaeb906c6971ec "$sound/conditional_decoder_q4.onnx_data"

# One by one, because a plain wait forgets which of them failed.
for download in $downloads; do wait "$download"; done
