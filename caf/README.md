# GameCarry CML workspace

`Workspace.hx` is the explicit composition root for GameCarry operations intent.
Folder presence does not add declarations; every declaration included in the
canonical document is listed by the root.

The files have intentionally separate owners:

- `apps/` owns product applications, deployables, hostname, and routes;
- `infra/` supplies GameCarry values to Cafetera's infrastructure and
  operations-intent contracts;
- `workspace/` supplies the desired development-tool posture;
- `policies/` names product policy refs but grants no effect; and
- `modules/` selects schema handlers from the exact locked Cafetera source.

This workspace describes intent only. It cannot inspect a machine, resolve a
secret, execute a command, approve an effect, claim deployment or health, or
mint an observation or receipt.
