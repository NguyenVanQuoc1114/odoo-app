# odoo-app

Repository ứng dụng **Odoo 17** trọn gói cho quy trình DevSecOps và triển khai trên Kubernetes (**RKE2** & **Kind local**).

## Cấu trúc thư mục

- `Dockerfile`: Đóng gói Odoo 17 (non-root user `odoo`) kèm `config/odoo.conf` và custom addons (`addons/custom_hello`).
- `helm/odoo-app/`: Helm Chart triển khai **Odoo 17 + PostgreSQL 15** kèm **Ingress**:
  - `values.yaml` & `values-prod.yaml`: Cấu hình chuẩn Production cho **RKE2**.
  - `values-dev.yaml`: Cấu hình gọn nhẹ cho **Kind K8s** ở local.
- `Jenkinsfile`: Pipeline DevSecOps tích hợp **Gitleaks**, **SonarQube**, **Checkov**, **Trivy**, đẩy image lên **Docker Hub** và deploy bằng **Helm**.
- `sonar-project.properties`: Cấu hình quét mã nguồn cho SonarQube.

## 3 thông số chốt sẵn cho RKE2

| Thành phần | Giá trị trong `values.yaml` / `values-prod.yaml` | Giá trị trong `values-dev.yaml` (Kind) |
| :--- | :--- | :--- |
| **StorageClass** | `longhorn` | `standard` |
| **IngressClass** | `cilium` | `nginx` |
| **Namespace** | `odoo` | `odoo-dev` |
| **Registry** | `docker.io/<your-dockerhub-user>/odoo-app` (Docker Hub) | `odoo-app:dev` (`IfNotPresent`) |

## Kiểm thử nhanh trên Kind K8s ở local

```powershell
# 1. Build image local
docker build -t odoo-app:dev .

# 2. Load image vào Kind cluster (ví dụ cluster tên odoo-dev)
kind load docker-image odoo-app:dev --name odoo-dev

# 3. Deploy bằng Helm với values-dev.yaml
helm upgrade --install odoo-dev ./helm/odoo-app `
  -n odoo-dev --create-namespace `
  -f ./helm/odoo-app/values-dev.yaml `
  --wait --timeout 5m

# 4. Kiểm tra qua Ingress (nginx)
curl.exe -i -H "Host: odoo.local" http://localhost/web/health
curl.exe -i -H "Host: odoo.local" http://localhost/custom/ping
```

## Cấu hình Credentials trên Jenkins

1. `dockerhub-creds` (*Username with password*): Tài khoản + Access Token Docker Hub.
2. `rke2-kubeconfig` (*Secret file*): File kubeconfig của cụm RKE2 đích.
3. **SonarQube Server** tên `SonarQube` trong *Manage Jenkins -> System* (kèm token SonarQube).
