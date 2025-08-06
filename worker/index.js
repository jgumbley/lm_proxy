const express = require('express');
const Minio = require('minio');
const { v4: uuidv4 } = require('uuid');

const app = express();
app.use(express.json({ limit: '10mb' }));

// MinIO client setup
const minioClient = new Minio.Client({
  endPoint: process.env.MINIO_ENDPOINT?.split(':')[0] || 'minio',
  port: parseInt(process.env.MINIO_ENDPOINT?.split(':')[1]) || 9000,
  useSSL: false,
  accessKey: process.env.MINIO_ACCESS_KEY || 'minioadmin',
  secretKey: process.env.MINIO_SECRET_KEY || 'minioadmin'
});

const BUCKET_NAME = process.env.MINIO_BUCKET || 'llm-logs';

// Initialize MinIO bucket
async function initializeBucket() {
  try {
    const exists = await minioClient.bucketExists(BUCKET_NAME);
    if (!exists) {
      await minioClient.makeBucket(BUCKET_NAME, 'us-east-1');
      console.log(`Created bucket: ${BUCKET_NAME}`);
    }
  } catch (error) {
    console.error('Error initializing bucket:', error);
  }
}

// Generate S3 key with Hive partitioning
function generateS3Key(timestamp, requestId) {
  const date = new Date(timestamp);
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');
  const hour = String(date.getHours()).padStart(2, '0');
  
  return `raw/year=${year}/month=${month}/day=${day}/hour=${hour}/${timestamp}-${requestId}.json`;
}

// Extract full payloads from Kong's http-log data
function extractFullPayloads(kongData) {
  const timestamp = new Date().toISOString();
  const requestId = kongData.request?.id || uuidv4();
  
  return {
    metadata: {
      timestamp: timestamp,
      request_id: requestId,
      flow_id: `${kongData.client_ip}:${kongData.request?.headers?.['x-forwarded-port'] || 'unknown'}->${kongData.service?.host}:${kongData.service?.port}`,
      duration_ms: kongData.latencies?.request || 0
    },
    request: {
      raw_http: reconstructHttpRequest(kongData),
      headers: kongData.request?.headers || {},
      body: parseRequestBody(kongData.request?.body || kongData.request?.raw_body),
      size: kongData.request?.size || 0
    },
    response: {
      raw_http: reconstructHttpResponse(kongData),
      headers: kongData.response?.headers || {},
      body: parseResponseBody(kongData.response?.body || kongData.response?.raw_body),
      size: kongData.response?.size || 0
    },
    network: {
      client_ip: kongData.client_ip,
      upstream_ip: kongData.tries?.[0]?.ip,
      upstream_port: kongData.tries?.[0]?.port,
      vpn_metadata: {
        source_network: "docker_bridge",
        exit_node: "wireguard_tunnel"
      }
    },
    kong_metadata: {
      service_name: kongData.service?.name,
      route_name: kongData.route?.name,
      latencies: kongData.latencies,
      upstream_status: kongData.upstream_status
    }
  };
}

// Reconstruct raw HTTP request
function reconstructHttpRequest(kongData) {
  if (!kongData.request) return '';
  
  const method = kongData.request.method || 'POST';
  const uri = kongData.request.uri || '/';
  const headers = kongData.request.headers || {};
  
  let httpRequest = `${method} ${uri} HTTP/1.1\r\n`;
  
  // Add headers
  for (const [key, value] of Object.entries(headers)) {
    httpRequest += `${key}: ${value}\r\n`;
  }
  
  httpRequest += '\r\n';
  
  // Add body if present
  if (kongData.request.body || kongData.request.raw_body) {
    const body = kongData.request.body || kongData.request.raw_body;
    httpRequest += typeof body === 'string' ? body : JSON.stringify(body);
  }
  
  return httpRequest;
}

// Reconstruct raw HTTP response
function reconstructHttpResponse(kongData) {
  if (!kongData.response) return '';
  
  const status = kongData.response.status || 200;
  const headers = kongData.response.headers || {};
  
  let httpResponse = `HTTP/1.1 ${status} OK\r\n`;
  
  // Add headers
  for (const [key, value] of Object.entries(headers)) {
    httpResponse += `${key}: ${value}\r\n`;
  }
  
  httpResponse += '\r\n';
  
  // Add body if present
  if (kongData.response.body || kongData.response.raw_body) {
    const body = kongData.response.body || kongData.response.raw_body;
    httpResponse += typeof body === 'string' ? body : JSON.stringify(body);
  }
  
  return httpResponse;
}

// Parse request body (handle JSON, form data, etc.)
function parseRequestBody(body) {
  if (!body) return null;
  
  if (typeof body === 'string') {
    try {
      return JSON.parse(body);
    } catch (e) {
      return body; // Return as string if not JSON
    }
  }
  
  return body;
}

// Parse response body
function parseResponseBody(body) {
  if (!body) return null;
  
  if (typeof body === 'string') {
    try {
      return JSON.parse(body);
    } catch (e) {
      return body; // Return as string if not JSON
    }
  }
  
  return body;
}

// Main logging endpoint
app.post('/log', async (req, res) => {
  try {
    console.log('Received Kong log data:', JSON.stringify(req.body, null, 2));
    
    const fullPayload = extractFullPayloads(req.body);
    const s3Key = generateS3Key(fullPayload.metadata.timestamp, fullPayload.metadata.request_id);
    
    // Store to MinIO
    const payloadJson = JSON.stringify(fullPayload, null, 2);
    await minioClient.putObject(BUCKET_NAME, s3Key, payloadJson, {
      'Content-Type': 'application/json',
      'x-threat-detection': 'raw-payload',
      'x-request-id': fullPayload.metadata.request_id
    });
    
    console.log(`Stored payload to: ${s3Key}`);
    res.json({ success: true, s3_key: s3Key });
    
  } catch (error) {
    console.error('Error processing log:', error);
    res.status(500).json({ error: error.message });
  }
});

// Health check endpoint
app.get('/health', (req, res) => {
  res.json({ status: 'healthy', bucket: BUCKET_NAME });
});

const PORT = 3000;
app.listen(PORT, async () => {
  await initializeBucket();
  console.log(`Kong logger running on port ${PORT}`);
  console.log(`MinIO bucket: ${BUCKET_NAME}`);
});