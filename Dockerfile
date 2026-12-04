FROM debian:bookworm-slim

RUN apt-get update && \
  apt-get install -y --no-install-recommends curl ca-certificates && \
  rm -rf /var/lib/apt/lists/* && \
  curl -fsSL https://raw.githubusercontent.com/iyilang/iyi/master/install.sh | sh

COPY . /spellr
WORKDIR /spellr
RUN /root/.local/bin/iyi build spellr.iyi -o /usr/local/bin/spellr

WORKDIR /app
ENTRYPOINT ["/usr/local/bin/spellr"]
