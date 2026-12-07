#!/usr/bin/env bash
set -euo pipefail

# Specific physical-device drivers; do not match whole driver families by prefix.
# Common PCI/ACPI, cloud NIC/storage, and nested virtualization stay available.
trim=(
  PHONET SCSI_DEBUG
  HID_HYPERX HID_MSI INTEL_THC_HID INTEL_QUICKSPI INTEL_QUICKI2C
  USB_XHCI_PCI_RENESAS USB_XHCI_PCI_PROM21 APPLE_MFI_FASTCHARGE
  SENSORS_ARCTIC_FAN_CONTROLLER SENSORS_GPD SENSORS_PROM21_XHCI
  SENSORS_LATTEPANDA_SIGMA_EC SENSORS_YOGAFAN SENSORS_SHT3x SENSORS_SHT4x
  VMD SCSI_LEAPRAID SCSI_LPFC SCSI_DC395x
  PCI_SW_SWITCHTEC INTEL_SSEI INTEL_SSEI_HW_HECI DCA
  AMD_AE4DMA AMD_PTDMA AMD_QDMA QCOM_HIDMA QCOM_HIDMA_MGMT
  EDAC_E752X EDAC_I82975X EDAC_I3000 EDAC_I3200 EDAC_X38
  EDAC_I5400 EDAC_I5100 EDAC_I7300 EDAC_IE31200
  AS21XXX_PHY AIR_AN8801_PHY QCOM_NET_PHYLIB
  MCTP_SERIAL MCTP_TRANSPORT_USB MCTP_TRANSPORT_USBLIB
  PTP_NETC_V4_TIMER SOUNDWIRE
)

# Optional in the kernel (module or built-in), but mandatory in this profile.
# Don't require Xen on series where the project's baseline has Xen disabled.
required=(
  INET IPV6 NET_NS TUN VETH BRIDGE NF_TABLES NFT_TPROXY NF_TPROXY_IPV4 NF_TPROXY_IPV6
  KVM VHOST_NET VHOST_VSOCK VIRTIO_PCI VIRTIO_NET VIRTIO_BLK SCSI_VIRTIO
  BLK_DEV_NVME VMXNET3 VMWARE_PVSCSI HYPERV_NET HYPERV_STORAGE ENA_ETHERNET GVE
)

mode=${1:?usage: cloud-guest.sh apply|verify [intel|amd]}
case "$mode" in
  apply)
    # --keep-case is needed for Linux symbols such as SCSI_DC395x.
    # Leave absent and already disabled symbols untouched.
    mapfile -t active < <(grep -E '^CONFIG_[[:alnum:]_]+=[ym]$' .config)
    declare -A enabled=()
    for setting in "${active[@]}"; do enabled[${setting%%=*}]=1; done
    args=()
    for symbol in "${trim[@]}"; do
      if [[ -v enabled[CONFIG_$symbol] ]]; then args+=(--disable "CONFIG_$symbol"); fi
    done
    if (( ${#args[@]} )); then scripts/config --keep-case "${args[@]}"; fi
    ;;
  verify)
    case "${2:-}" in
      intel) required+=(KVM_INTEL) ;;
      amd) required+=(KVM_AMD) ;;
      *) echo 'Cloud config verification requires intel or amd' >&2; exit 2 ;;
    esac
    errors=0
    for symbol in "${trim[@]}"; do
      if grep -Eq "^CONFIG_${symbol}=[ym]$" .config; then
        echo "VPS trim: CONFIG_${symbol} is still enabled after olddefconfig" >&2
        errors=1
      fi
    done
    for symbol in "${required[@]}"; do
      if ! grep -Eq "^CONFIG_${symbol}=[ym]$" .config; then
        echo "VPS compatibility: CONFIG_${symbol} is missing after olddefconfig" >&2
        errors=1
      fi
    done
    exit "$errors"
    ;;
  *) echo "Unknown cloud config mode: $mode" >&2; exit 2 ;;
esac
