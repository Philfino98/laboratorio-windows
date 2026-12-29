packer {
  required_version = ">= 1.10.0"
  required_plugins {
    hyperv = {
      source  = "github.com/hashicorp/hyperv"
      version = ">= 1.1.5"
    }
    qemu = {
      source  = "github.com/hashicorp/qemu"
      version = ">= 1.1.8"
    }
    vagrant = {
      source  = "github.com/hashicorp/vagrant"
      version = ">= 1.1.5"
    }
  }
}

variable "iso" {
  type        = string
  description = "ISO de avaliacao do Windows 11 Enterprise, baixada do Centro de Avaliacao da Microsoft"
}

variable "iso_sha256" {
  type        = string
  description = "Resultado de Get-FileHash -Algorithm SHA256 na ISO"
}

variable "comutador" {
  type    = string
  default = "Default Switch"
}

variable "memoria_mb" {
  type    = number
  default = 4096
}

variable "processadores" {
  type    = number
  default = 4
}

variable "disco_mb" {
  type    = number
  default = 81920
}

variable "senha" {
  type      = string
  default   = "lab"
  sensitive = true
}

variable "saida" {
  type    = string
  default = "saida"
}

locals {
  desligar = "shutdown /s /t 10 /f /d p:4:1 /c \"Packer\""
  teclas   = [join("", [for i in range(25) : "<enter><wait1s>"])]
}

source "hyperv-iso" "windows11" {
  iso_url              = var.iso
  iso_checksum         = "sha256:${var.iso_sha256}"
  vm_name              = "laboratorio-windows11"
  generation           = 2
  enable_secure_boot   = true
  secure_boot_template = "MicrosoftWindows"
  enable_tpm           = true
  switch_name          = var.comutador
  cpus                 = var.processadores
  memory               = var.memoria_mb
  disk_size            = var.disco_mb
  first_boot_device    = "DVD"
  boot_wait            = "2s"
  boot_command         = local.teclas
  cd_files             = ["resposta/autounattend.xml", "resposta/winrm.ps1"]
  cd_label             = "RESPOSTA"
  communicator         = "winrm"
  winrm_username       = "lab"
  winrm_password       = var.senha
  winrm_use_ssl        = true
  winrm_insecure       = true
  winrm_use_ntlm       = true
  winrm_timeout        = "2h"
  shutdown_command     = local.desligar
  shutdown_timeout     = "30m"
  headless             = true
  output_directory     = "${var.saida}/hyperv"
}

source "qemu" "windows11" {
  iso_url            = var.iso
  iso_checksum       = "sha256:${var.iso_sha256}"
  vm_name            = "laboratorio-windows11.qcow2"
  accelerator        = "kvm"
  machine_type       = "q35,smm=on"
  cpu_model          = "host"
  cpus               = var.processadores
  memory             = var.memoria_mb
  disk_size          = "${var.disco_mb}M"
  disk_interface     = "ide"
  disk_cache         = "unsafe"
  disk_discard       = "unmap"
  format             = "qcow2"
  cdrom_interface    = "ide"
  net_device         = "e1000e"
  efi_boot           = true
  efi_firmware_code  = "/usr/share/OVMF/OVMF_CODE_4M.ms.fd"
  efi_firmware_vars  = "/usr/share/OVMF/OVMF_VARS_4M.ms.fd"
  vtpm               = true
  tpm_device_type    = "tpm-crb"
  boot_wait          = "2s"
  boot_command       = local.teclas
  cd_files           = ["resposta/autounattend.xml", "resposta/winrm.ps1"]
  cd_label           = "RESPOSTA"
  communicator       = "winrm"
  winrm_username     = "lab"
  winrm_password     = var.senha
  winrm_use_ssl      = true
  winrm_insecure     = true
  winrm_use_ntlm     = true
  winrm_timeout      = "2h"
  shutdown_command   = local.desligar
  shutdown_timeout   = "30m"
  headless           = true
  qemuargs           = [["-global", "driver=cfi.pflash01,property=secure,value=on"]]
  output_directory   = "${var.saida}/qemu"
}

build {
  sources = ["source.hyperv-iso.windows11", "source.qemu.windows11"]

  provisioner "powershell" {
    inline = [
      "$ErrorActionPreference = 'Stop'",
      "$o = Get-CimInstance Win32_OperatingSystem",
      "$m = Get-MpComputerStatus",
      "[pscustomobject]@{ Windows = $o.Caption; Build = $o.BuildNumber; SecureBoot = (Confirm-SecureBootUEFI); TPM = (Get-Tpm).TpmPresent; Defender = $m.RealTimeProtectionEnabled; MemoriaGB = [math]::Round($o.TotalVisibleMemorySize / 1MB, 1) } | Format-List | Out-String",
      "New-Item -ItemType Directory -Force C:\\lab | Out-Null",
      "Get-CimInstance Win32_Service | Select-Object Name, StartMode, State | Export-Csv C:\\lab\\servicos-originais.csv -NoTypeInformation -Encoding UTF8"
    ]
  }

  provisioner "file" {
    direction   = "download"
    source      = "C:/lab/servicos-originais.csv"
    destination = "${var.saida}/servicos-originais.csv"
  }

  post-processor "vagrant" {
    only                 = ["hyperv-iso.windows11"]
    output               = "${var.saida}/laboratorio-windows11.box"
    vagrantfile_template = "../vagrant/Vagrantfile.modelo"
  }
}
