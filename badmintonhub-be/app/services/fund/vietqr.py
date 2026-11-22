"""VietQR (NAPAS 247, EMVCo merchant-presented QR) payload for a bank transfer with a fixed
amount and content (F08 UC-08-02 step 4). Any Vietnamese banking app can scan it."""

# bank_code → (NAPAS BIN, short name). Common banks only; extend as clubs need them.
BANKS: dict[str, tuple[str, str]] = {
    "ICB": ("970415", "VietinBank"),
    "VCB": ("970436", "Vietcombank"),
    "BIDV": ("970418", "BIDV"),
    "VBA": ("970405", "Agribank"),
    "TCB": ("970407", "Techcombank"),
    "MB": ("970422", "MB Bank"),
    "ACB": ("970416", "ACB"),
    "VPB": ("970432", "VPBank"),
    "TPB": ("970423", "TPBank"),
    "STB": ("970403", "Sacombank"),
    "HDB": ("970437", "HDBank"),
    "VIB": ("970441", "VIB"),
    "SHB": ("970443", "SHB"),
    "MSB": ("970426", "MSB"),
    "OCB": ("970448", "OCB"),
    "EIB": ("970431", "Eximbank"),
    "LPB": ("970449", "LPBank"),
    "SEAB": ("970440", "SeABank"),
}


def _tlv(tag: str, value: str) -> str:
    return f"{tag}{len(value):02d}{value}"


def crc16_ccitt(data: bytes) -> str:
    crc = 0xFFFF
    for b in data:
        crc ^= b << 8
        for _ in range(8):
            crc = ((crc << 1) ^ 0x1021) if crc & 0x8000 else (crc << 1)
            crc &= 0xFFFF
    return f"{crc:04X}"


def vietqr_payload(bank_code: str, account_no: str, amount: int, content: str) -> str:
    bin_ = BANKS[bank_code][0]
    beneficiary = _tlv("00", bin_) + _tlv("01", account_no)
    merchant = _tlv("00", "A000000727") + _tlv("01", beneficiary) + _tlv("02", "QRIBFTTA")
    body = (
        _tlv("00", "01")
        + _tlv("01", "12")  # dynamic QR: one payment
        + _tlv("38", merchant)
        + _tlv("53", "704")  # VND
        + _tlv("54", str(amount))
        + _tlv("58", "VN")
        + _tlv("62", _tlv("08", content))
        + "6304"
    )
    return body + crc16_ccitt(body.encode())


def bank_name(bank_code: str | None) -> str | None:
    return BANKS[bank_code][1] if bank_code in BANKS else None
