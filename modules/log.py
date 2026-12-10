def log(message: str, type: str) -> None:
    with open("logs.txt", "a") as f:
        f.write(f"[{type}] {message}\n")
    print(f"[{type}] {message}")