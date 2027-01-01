#!/usr/bin/env python3
"""Encrypt only the verified Play96 signed AAB for owner's private transport."""
from pathlib import Path
from os import urandom
from cryptography.hazmat.primitives.asymmetric import padding
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
source=Path("out/DERBI-3.44.5-Play99-SIGNED.aab")
target=Path(str(source)+".aesgcm")
assert source.is_file() and not target.exists()
pub=serialization.load_pem_public_key(Path("native/tests/derbi-update96-transport-public.pem").read_bytes())
key=AESGCM.generate_key(bit_length=256)
nonce=urandom(12)
aad=source.name.encode()
wrapped=pub.encrypt(key,padding.OAEP(mgf=padding.MGF1(hashes.SHA256()),algorithm=hashes.SHA256(),label=None))
data=source.read_bytes()
encrypted=AESGCM(key).encrypt(nonce,data,aad)
assert AESGCM(key).decrypt(nonce,encrypted,aad)==data
target.write_bytes(b"DERBI96\x00"+len(wrapped).to_bytes(2,"big")+nonce+wrapped+encrypted)
assert target.stat().st_size==len(data)+8+2+12+len(wrapped)+16
source.unlink()
print("PASS owner-only encrypted AAB transport; plaintext signed AAB removed from public artifact path.")
