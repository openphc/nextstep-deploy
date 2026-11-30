#!/bin/sh
# Declares the exchanges, queues and bindings through the RabbitMQ management API. Safe to run again:
# declaring what already exists with the same settings changes nothing. Changing a queue's settings
# later needs the queue deleted first (RabbitMQ refuses to redeclare it with other arguments).
# Needs: RABBITMQ_HOST, RABBITMQ_USER, RABBITMQ_PASSWORD. RABBITMQ_MGMT_PORT defaults to 15672.
set -eu
BASE="http://${RABBITMQ_HOST}:${RABBITMQ_MGMT_PORT:-15672}/api"
api() { # method path json
  curl -fsS -o /dev/null -u "${RABBITMQ_USER}:${RABBITMQ_PASSWORD}" -H 'content-type: application/json' \
       -X "$1" "${BASE}$2" -d "$3"
}
V='%2F'                      # the default virtual host "/"
MAX_DELIVERIES="${MAX_DELIVERIES:-8}"

# Exchanges: cce carries the CCE messages, cce.dlx collects the ones that keep failing.
api PUT "/exchanges/$V/cce"     '{"type":"topic","durable":true}'
api PUT "/exchanges/$V/cce.dlx" '{"type":"direct","durable":true}'

# queue <name> <routing key on cce>
queue() {
  name="$1"; key="$2"
  # Quorum queue: survives a node loss. After MAX_DELIVERIES failed deliveries the message goes to cce.dlx.
  api PUT "/queues/$V/$name" "{\"durable\":true,\"arguments\":{\"x-queue-type\":\"quorum\",\"x-delivery-limit\":${MAX_DELIVERIES},\"x-dead-letter-exchange\":\"cce.dlx\",\"x-dead-letter-routing-key\":\"${name}\",\"x-dead-letter-strategy\":\"at-least-once\",\"x-overflow\":\"reject-publish\"}}"
  api POST "/bindings/$V/e/cce/q/$name" "{\"routing_key\":\"${key}\"}"
  # The dead-letter queue the admin portal lists (OPHC-83).
  api PUT "/queues/$V/$name.dead" '{"durable":true,"arguments":{"x-queue-type":"quorum"}}'
  api POST "/bindings/$V/e/cce.dlx/q/$name.dead" "{\"routing_key\":\"${name}\"}"
}
queue journey.alert              alert
queue notification.alert         alert
queue journey.referral_workplan  referral_workplan
echo "rabbitmq topology declared"
