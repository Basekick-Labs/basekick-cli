# The basekick MCP server's image (#613): ghcr.io/basekick-labs/basekick.
# It's basekick-cli's Dockerfile (copied there from the platform's
# deploy/cli/), built by that repo's publish workflow with the release
# directory deploy/cli/release.sh made as its context, for linux/amd64 and
# linux/arm64. Nothing is compiled here: it holds the released binary.
#
#   docker run -i --rm -e BASEKICK_TOKEN ghcr.io/basekick-labs/basekick
#
# Only the CA certificates come from Alpine, pinned by digest.
FROM alpine:3.23@sha256:469c9ea410b9215eaee7976ba6c0639039b444be8e5d638f7abbada189971eb2 AS certs

FROM scratch
ARG TARGETARCH
COPY --from=certs /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt
# --chmod: a workflow artifact loses file modes, and 65534 must exec it.
COPY --chmod=0755 bin/linux_${TARGETARCH}/basekick /basekick
COPY --chmod=0644 LICENSE.txt THIRD_PARTY_NOTICES.txt /
# The MCP Registry checks this label names the server (server.json's name).
LABEL io.modelcontextprotocol.server.name="ai.basekick/basekick" \
      org.opencontainers.image.source="https://github.com/Basekick-Labs/basekick-cli" \
      org.opencontainers.image.description="Basekick's MCP server" \
      org.opencontainers.image.licenses="LicenseRef-Basekick-Proprietary"
USER 65534:65534
ENTRYPOINT ["/basekick"]
# A token or nothing: never a server that offers only signup.
CMD ["mcp", "--require-token"]
