# Moving from the existing server to GKE

The interim setup (OPHC-176) was built so that the move is a change of target, not a rewrite. The same
images, the same manifests and the same migration run on both.

## What stays the same

* The images and their tags (built by CI, pushed to a registry).
* `k8s/base` and `k8s/services`: the Deployment and Service of each service.
* The `nextstep-database` repo and its migration image: the schema is applied the same way.
* Argo CD as the deploy tool, watching a folder in Git.
* Configuration through environment variables and a Secret named `nextstep-db`.

## What changes

| Item | On the existing server | On GKE |
| --- | --- | --- |
| Cluster | single-node k3s | GKE (OPHC-35) |
| Argo CD | installed by `bootstrap/install-k3s-argocd.sh` | install on GKE, or a GKE-managed option, same Application |
| Database | `postgres.yaml` (a StatefulSet, dev only) | Cloud SQL (OPHC-36); remove `postgres.yaml`, set `DB_HOST` to the Cloud SQL address or proxy |
| Image registry | `ghcr.io/openphc` | Artifact Registry (OPHC-37); change the image names in `k8s/*/kustomization.yaml` and the registry in `build-image.yml` |
| Secrets | `bootstrap/create-secrets.sh` into the cluster (Kubernetes Secrets) | Secret Manager with the External Secrets operator, or Workload Identity; the Secret names stay the same |
| Ingress | none yet | GKE Gateway with Cloud Armor (OPHC-40, OPHC-147) |
| Event queue | RabbitMQ StatefulSet, one node (OPHC-27, OPHC-41) | RabbitMQ with three nodes for quorum queues, inside GKE (RabbitMQ operator) or managed; same as UHIS to confirm; the topology script and queue names are unchanged |

## Steps

1. Create the GKE projects, cluster, Cloud SQL and Artifact Registry (OPHC-34 to 39).
2. Copy `k8s/dev` to `k8s/prod` (or a `gke-dev` folder). Delete `postgres.yaml`. Change `DB_HOST` in `common-config.yaml`.
3. Point the reusable workflow at Artifact Registry; CI then pushes there and `bump-tag.sh` edits the new folder.
4. Create the secrets in the new cluster.
5. Install Argo CD and apply an Application that points at the new folder.
6. Run the migration once against Cloud SQL (the Job does this on first sync). Check `public.schema_migration`.
7. Switch traffic: the app's API base URL moves by remote config, then the old server's environment is left running for a week and removed.

## Things to check on the day

* The migration needs a database role that can create extensions (`ltree`, `pg_trgm`, `btree_gist`) and roles. On Cloud SQL, that is the `postgres` user or an equivalent with `cloudsqlsuperuser`; the three extensions are on Cloud SQL's supported list. Confirm before the move.
* Cloud SQL major version. The schema was tested on PostgreSQL 18; if Cloud SQL offers only an older version, run the tests (`nextstep-database/v0.5/test`) on that version first.
* RabbitMQ: confirm with the UHIS team how they run it in prod, and use the same version. The queues are quorum queues, which need three nodes to be safe.
* Resource requests in `deployment.yaml` are small defaults. Set them from what dev showed.
