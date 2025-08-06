const Minio = require('minio');

// MinIO client setup
const minioClient = new Minio.Client({
  endPoint: process.env.MINIO_ENDPOINT?.split(':')[0] || 'localhost',
  port: parseInt(process.env.MINIO_ENDPOINT?.split(':')[1]) || 9000,
  useSSL: false,
  accessKey: process.env.MINIO_ACCESS_KEY || 'minioadmin',
  secretKey: process.env.MINIO_SECRET_KEY || 'minioadmin'
});

const BUCKET_NAME = process.env.MINIO_BUCKET || 'llm-logs';

async function setupMinIO() {
  try {
    console.log('Setting up MinIO bucket and policies...');
    
    // Create bucket if it doesn't exist
    const exists = await minioClient.bucketExists(BUCKET_NAME);
    if (!exists) {
      await minioClient.makeBucket(BUCKET_NAME, 'us-east-1');
      console.log(`✅ Created bucket: ${BUCKET_NAME}`);
    } else {
      console.log(`✅ Bucket ${BUCKET_NAME} already exists`);
    }
    
    // Set bucket policy for threat detection tools
    const policy = {
      Version: "2012-10-17",
      Statement: [
        {
          Effect: "Allow",
          Principal: { "AWS": "*" },
          Action: [
            "s3:GetBucketLocation",
            "s3:ListBucket"
          ],
          Resource: `arn:aws:s3:::${BUCKET_NAME}`
        },
        {
          Effect: "Allow",
          Principal: { "AWS": "*" },
          Action: [
            "s3:GetObject",
            "s3:PutObject"
          ],
          Resource: `arn:aws:s3:::${BUCKET_NAME}/*`
        }
      ]
    };
    
    await minioClient.setBucketPolicy(BUCKET_NAME, JSON.stringify(policy));
    console.log('✅ Set bucket policy for external tool access');
    
    // Set lifecycle policy for log rotation (optional)
    const lifecycleConfig = `
      <LifecycleConfiguration>
        <Rule>
          <ID>threat-detection-logs</ID>
          <Status>Enabled</Status>
          <Transition>
            <Days>30</Days>
            <StorageClass>GLACIER</StorageClass>
          </Transition>
          <Expiration>
            <Days>365</Days>
          </Expiration>
        </Rule>
      </LifecycleConfiguration>
    `;
    
    console.log('✅ MinIO setup complete');
    console.log(`📊 Access MinIO Console at: http://localhost:9001`);
    console.log(`🔑 Username: minioadmin`);
    console.log(`🔑 Password: minioadmin`);
    console.log(`📁 Bucket: ${BUCKET_NAME}`);
    
  } catch (error) {
    console.error('❌ Error setting up MinIO:', error);
    process.exit(1);
  }
}

setupMinIO();