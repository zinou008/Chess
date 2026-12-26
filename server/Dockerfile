FROM node:22-slim
RUN apt-get update && apt-get install -y curl ca-certificates && \
    curl -fsSL https://github.com/official-stockfish/Stockfish/releases/download/sf_18/stockfish-ubuntu-x86-64-avx2.tar | tar x -C /opt
COPY server.js /app/
ENV STOCKFISH=/opt/stockfish/stockfish-ubuntu-x86-64-avx2
CMD ["node", "/app/server.js"]
