FROM debian:bookworm-slim AS build

RUN apt-get update && \
  apt-get install -y --no-install-recommends curl ca-certificates gcc libc6-dev && \
  rm -rf /var/lib/apt/lists/* && \
  curl -fsSL https://raw.githubusercontent.com/iyilang/iyi/master/install.sh | sh

COPY . /spellr
WORKDIR /spellr
RUN /root/.local/bin/iyi build --release spellr.iyi -o /spellr-bin

FROM debian:bookworm-slim
COPY --from=build /spellr-bin /usr/local/bin/spellr

WORKDIR /app
ENTRYPOINT ["/usr/local/bin/spellr"]
