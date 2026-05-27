locals {
  global_tags = {
    owner       = var.owner
    cost_center = var.cost_center
    stage       = "05-ecs-workloads"
  }

  vpc_cidr = data.terraform_remote_state.network.outputs.network_vpc_cidrs[var.network_domain]

  subnet_dmz_host = data.terraform_remote_state.dmz.outputs.dmz_subnet_ids_by_domain[var.network_domain][var.dmz_host_subnet_segment]

  subnet_elb_lb  = data.terraform_remote_state.dmz.outputs.dmz_subnet_ids_by_domain[var.network_domain][var.elb_subnet_segment]
  subnet_elb_ecs = data.terraform_remote_state.dmz.outputs.dmz_subnet_ids_by_domain[var.network_domain][var.elb_ecs_backend_subnet_segment]

  cloud_init_dmz = <<-EOT
    #cloud-config
    package_update: true
    packages:
      - nginx
    runcmd:
      - [ systemctl, enable, nginx.service ]
      - [ systemctl, start, nginx.service ]
      - [ sh, -c, "echo '<h1>DMZ multiport test</h1><p>SSH 22, HTTP 80, WireGuard UDP 51820</p>' > /var/www/html/index.nginx-debian.html" ]
  EOT

  # Sin apt: en subred privada sin NAT, nginx no se puede instalar y el ELB queda en 502.
  # python3 viene en la imagen Ubuntu server; systemd mantiene el servicio tras reboot.
  cloud_init_elb = join("\n", [
    "#!/bin/bash",
    "set -euxo pipefail",
    "install -d -m 0755 /opt/elb-demo",
    "echo '<h1>Hello from ECS behind ELB</h1><p>Internet -> EIP -> ELB -> ECS</p>' > /opt/elb-demo/index.html",
    "cat > /etc/systemd/system/elb-demo-http.service <<'UNIT'",
    "[Unit]",
    "Description=ELB demo HTTP (python3, sin dependencia de mirrors)",
    "After=network-online.target",
    "Wants=network-online.target",
    "",
    "[Service]",
    "Type=simple",
    "WorkingDirectory=/opt/elb-demo",
    "ExecStart=/usr/bin/python3 -m http.server 80 --bind 0.0.0.0",
    "Restart=on-failure",
    "RestartSec=3",
    "",
    "[Install]",
    "WantedBy=multi-user.target",
    "UNIT",
    "systemctl daemon-reload",
    "systemctl enable --now elb-demo-http.service",
  ])
}
