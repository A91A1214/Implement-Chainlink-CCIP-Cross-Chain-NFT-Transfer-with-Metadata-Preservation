FROM node:18-slim

WORKDIR /app

# Install dependencies in a separate layer
COPY package*.json ./
RUN npm install --production

# Copy application code
COPY . .

# Use node directly to avoid npm overhead and signal handling issues
ENTRYPOINT ["node", "cli/transfer.js"]
