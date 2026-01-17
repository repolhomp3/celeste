# Stellarium Docker Container

Containerized version of Stellarium - the open-source planetarium software for visualizing commercial orbital vehicles and celestial objects.

## Prerequisites

- Docker and Docker Compose
- X11 server (for local deployment)
- VNC client like RealVNC, TigerVNC, or Remmina (for EKS deployment)
- AWS CLI and kubectl (for EKS deployment)

---

## Local Deployment with Docker

### Build

```bash
docker-compose build
```

### Run

1. Allow X11 connections:
```bash
xhost +local:docker
```

2. Start Stellarium:
```bash
docker-compose up
```

3. The GUI will appear on your local display with GPU acceleration

### Alternative: Direct Docker Run

```bash
docker run --rm \
  -e DISPLAY=$DISPLAY \
  -v /tmp/.X11-unix:/tmp/.X11-unix \
  --device /dev/dri:/dev/dri \
  stellarium:latest
```

### Cleanup

```bash
xhost -local:docker
docker-compose down
```

---

## EKS Deployment with GPU and VNC

### Prerequisites

- EKS cluster with GPU node pool (g4dn, g5, p3, etc.)
- NVIDIA device plugin installed on cluster
- ECR repository created

### Step 1: Build VNC-enabled Image

```bash
docker build -f Dockerfile.eks -t stellarium:eks .
```

### Step 2: Push to ECR

```bash
# Login to ECR
aws ecr get-login-password --region us-east-1 | \
  docker login --username AWS --password-stdin \
  <ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com

# Create repository (if needed)
aws ecr create-repository --repository-name stellarium --region us-east-1

# Tag and push
docker tag stellarium:eks <ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/stellarium:latest
docker push <ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/stellarium:latest
```

### Step 3: Update Deployment Manifest

Edit `eks-deployment.yaml` and replace `<YOUR_ECR_REPO>` with your ECR repository URL:

```yaml
image: <ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/stellarium:latest
```

### Step 4: Deploy to EKS

```bash
# Ensure NVIDIA device plugin is installed
kubectl apply -f https://raw.githubusercontent.com/NVIDIA/k8s-device-plugin/v0.14.0/nvidia-device-plugin.yml

# Deploy Stellarium
kubectl apply -f eks-deployment.yaml

# Check pod status
kubectl get pods -l app=stellarium

# Get LoadBalancer endpoint
kubectl get svc stellarium
```

### Step 5: Connect via VNC

1. Get the LoadBalancer DNS:
```bash
LB_DNS=$(kubectl get svc stellarium -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
echo "VNC Server: $LB_DNS:5900"
```

2. Open your VNC client and connect to:
   - **Host**: `<LoadBalancer-DNS>:5900`
   - **Port**: `5900`
   - **Password**: None (unencrypted - see security note below)

3. You should see Stellarium running with GPU acceleration!

### Monitoring

```bash
# View logs
kubectl logs -f deployment/stellarium

# Check GPU usage
kubectl exec -it deployment/stellarium -- nvidia-smi

# Port forward for local testing (alternative to LoadBalancer)
kubectl port-forward svc/stellarium 5900:5900
# Then connect VNC to localhost:5900
```

### Scaling

```bash
# Scale up for multiple users
kubectl scale deployment stellarium --replicas=3

# Each pod gets its own GPU and VNC endpoint
```

---

## Security Considerations

### For Production Use:

1. **Add VNC password**: Modify `Dockerfile.eks` to include:
   ```dockerfile
   RUN mkdir ~/.vnc && x11vnc -storepasswd yourpassword ~/.vnc/passwd
   CMD ... x11vnc -rfbauth ~/.vnc/passwd ...
   ```

2. **Use TLS/SSL**: Add `-ssl` flag to x11vnc

3. **Restrict access**: Use Security Groups or Network Policies:
   ```bash
   # Limit LoadBalancer to your IP
   kubectl annotate service stellarium \
     service.beta.kubernetes.io/aws-load-balancer-source-ranges="YOUR_IP/32"
   ```

4. **Use VPN or bastion**: Don't expose VNC directly to internet

---

## Troubleshooting

### Local Docker Issues

**Problem**: "cannot open display"
```bash
# Solution: Re-run xhost
xhost +local:docker
```

**Problem**: Slow performance
```bash
# Check GPU access
docker run --rm --device /dev/dri:/dev/dri stellarium:latest glxinfo | grep "OpenGL renderer"
```

### EKS Issues

**Problem**: Pod stuck in Pending
```bash
# Check GPU availability
kubectl describe node | grep nvidia.com/gpu

# Verify device plugin
kubectl get pods -n kube-system | grep nvidia
```

**Problem**: Can't connect to VNC
```bash
# Check service
kubectl get svc stellarium

# Check pod logs
kubectl logs -l app=stellarium

# Test from within cluster
kubectl run -it --rm debug --image=busybox --restart=Never -- \
  telnet stellarium 5900
```

**Problem**: Black screen in VNC
```bash
# Check Xvfb is running
kubectl exec -it deployment/stellarium -- ps aux | grep Xvfb

# Restart pod
kubectl rollout restart deployment stellarium
```

---

## Architecture

### Local Deployment
```
┌─────────────────┐
│  Your Desktop   │
│                 │
│  ┌───────────┐  │
│  │ X11 Server│  │
│  └─────▲─────┘  │
│        │        │
└────────┼────────┘
         │
    ┌────▼─────┐
    │  Docker  │
    │Container │
    │          │
    │Stellarium│
    │   +GPU   │
    └──────────┘
```

### EKS Deployment
```
┌──────────────┐      ┌─────────────────────┐
│  VNC Client  │─────▶│  AWS LoadBalancer   │
│ (Your PC)    │      └──────────┬──────────┘
└──────────────┘                 │
                                 │
                    ┌────────────▼────────────┐
                    │     EKS Cluster         │
                    │                         │
                    │  ┌──────────────────┐   │
                    │  │  GPU Node (g4dn) │   │
                    │  │                  │   │
                    │  │  ┌────────────┐  │   │
                    │  │  │   Xvfb     │  │   │
                    │  │  │  x11vnc    │  │   │
                    │  │  │ Stellarium │  │   │
                    │  │  │  + NVIDIA  │  │   │
                    │  │  └────────────┘  │   │
                    │  └──────────────────┘   │
                    └─────────────────────────┘
```

---

## Features

- ✅ GPU-accelerated rendering (NVIDIA RTX support)
- ✅ Real-time sky simulation
- ✅ Satellite tracking for orbital vehicles
- ✅ Remote access via VNC for cloud deployment
- ✅ Scalable on Kubernetes
- ✅ Persistent configuration storage

---

## Resources

- [Stellarium Official Site](https://stellarium.org/)
- [Stellarium GitHub](https://github.com/Stellarium/stellarium)
- [EKS GPU AMI Guide](https://docs.aws.amazon.com/eks/latest/userguide/gpu-ami.html)
- [NVIDIA Device Plugin](https://github.com/NVIDIA/k8s-device-plugin)

---

## License

Stellarium is licensed under GPL v2. This containerization is provided as-is for educational and research purposes.
