from dataclasses import dataclass


@dataclass(frozen=True)
class OrderKey:
    event_id: str
    server_seq: int | None
    device_seq: int | None


def order_for_projection(keys: list[OrderKey]) -> list[OrderKey]:
    for key in keys:
        if key.server_seq is None and key.device_seq is None:
            raise ValueError(f"event {key.event_id} has neither server_seq nor device_seq")

    def sort_key(key: OrderKey) -> tuple[int, int, str]:
        if key.server_seq is not None:
            return (0, key.server_seq, key.event_id)
        return (1, key.device_seq or 0, key.event_id)

    return sorted(keys, key=sort_key)
