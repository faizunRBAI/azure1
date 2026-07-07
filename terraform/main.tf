terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }

  backend "azurerm" {}
}

provider "azurerm" {
  features {}
}

variable "project_name" {}
variable "public_key" {}

variable "location" {
  default = "eastus"
}

variable "vm_size" {
  default = "Standard_DS1_v2"
}

#  Resource Group 
resource "azurerm_resource_group" "app-resource-group" {
  name     = "${var.project_name}-rg"
  location = var.location

  tags = {
    Project   = var.project_name
    ManagedBy = "udap"
  }
}

#  Virtual Network 
resource "azurerm_virtual_network" "app-vnet" {
  name                = "${var.project_name}-vnet"
  address_space       = ["10.0.0.0/16"]
  location            = azurerm_resource_group.app-resource-group.location
  resource_group_name = azurerm_resource_group.app-resource-group.name

  tags = {
    Project   = var.project_name
    ManagedBy = "udap"
  }
}

#  Subnet 
resource "azurerm_subnet" "app-subnet" {
  name                 = "${var.project_name}-subnet"
  resource_group_name  = azurerm_resource_group.app-resource-group.name
  virtual_network_name = azurerm_virtual_network.app-vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}

#  Public IP 
resource "azurerm_public_ip" "app-public-ip" {
  name                = "${var.project_name}-public-ip"
  location            = azurerm_resource_group.app-resource-group.location
  resource_group_name = azurerm_resource_group.app-resource-group.name
  allocation_method   = "Static"

  tags = {
    Project   = var.project_name
    ManagedBy = "udap"
  }
}

#  Network Security Group 
resource "azurerm_network_security_group" "app-nsg" {
  name                = "${var.project_name}-nsg"
  location            = azurerm_resource_group.app-resource-group.location
  resource_group_name = azurerm_resource_group.app-resource-group.name

  security_rule {
    name                       = "allow-ssh"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "allow-app"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "8000"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = {
    Project   = var.project_name
    ManagedBy = "udap"
  }
}

#  Network Interface 
resource "azurerm_network_interface" "app-nic" {
  name                = "${var.project_name}-nic"
  location            = azurerm_resource_group.app-resource-group.location
  resource_group_name = azurerm_resource_group.app-resource-group.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.app-subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.app-public-ip.id
  }

  tags = {
    Project   = var.project_name
    ManagedBy = "udap"
  }
}

resource "azurerm_network_interface_security_group_association" "app-nic-nsg" {
  network_interface_id      = azurerm_network_interface.app-nic.id
  network_security_group_id = azurerm_network_security_group.app-nsg.id
}

#  Linux Virtual Machine 
resource "azurerm_linux_virtual_machine" "app-vm" {
  name                = "${var.project_name}-vm"
  resource_group_name = azurerm_resource_group.app-resource-group.name
  location            = azurerm_resource_group.app-resource-group.location
  size                = var.vm_size

  admin_username                  = "ubuntu"
  disable_password_authentication = true

  admin_ssh_key {
    username   = "ubuntu"
    public_key = var.public_key
  }

  network_interface_ids = [
    azurerm_network_interface.app-nic.id,
  ]

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }

  tags = {
    Project   = var.project_name
    ManagedBy = "udap"
    Name      = "${var.project_name}-app"
  }
}

#  Outputs 
output "instance_public_ip" {
  value = azurerm_public_ip.app-public-ip.ip_address
}

output "app_url" {
  value = "http://${azurerm_public_ip.app-public-ip.ip_address}:8000"
}